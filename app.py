"""第六组 · 生成式人工智能成果库。仅在本机运行。"""

import os, json, secrets, getpass, sys, re, unicodedata
from pathlib import Path
from datetime import date
from decimal import Decimal
from flask import (
    Flask,
    request,
    render_template,
    session,
    abort,
    redirect,
    flash,
    url_for,
)
import pymysql
from db import MAX_INT, connect, install, missing_objects, query, read, valid_date

ROOT = Path(__file__).resolve().parent
META = json.loads((ROOT / "schema.json").read_text(encoding="utf8"))
REVIEW_FIELDS = {"verify_status", "verify_basis", "verify_method", "paper_id",
                 "patent_id", "researcher_id", "institution_id"}


def add_fields(tab):
    """模板和 /add 共用可写字段。单列自增主键、核验信息由系统填写。"""
    _, fields, primary, *_ = META[tab]
    for name, sql_type, required, label in fields:
        if name == primary or (tab == "source_record" and name in REVIEW_FIELDS):
            continue
        size = re.fullmatch(r"VARCHAR\((\d+)\)", sql_type)
        yield dict(name=name, label=label, required=required == "必填",
                   type={"DATE": "date", "INT": "number"}.get(sql_type, "text"),
                   maxlength=int(size[1]) if size else None)


ADD_FIELDS = {tab: list(add_fields(tab)) for tab in META}
app = Flask(__name__)
app.secret_key = secrets.token_bytes(32)
app.config.update(
    SESSION_COOKIE_SAMESITE="Strict",
    MAX_CONTENT_LENGTH=512000,
    TRUSTED_HOSTS=["localhost", "127.0.0.1"],
)
titles = [
    "成果检索",
    "年度趋势",
    "研究人员",
    "机构合作",
    "跨源关联",
    "质量检查",
    "来源核验",
    "数据维护",
]
notes = [
    "按规范成果计数。点击标题查看作者、署名机构、关键词及原始记录。",
    "论文按发表年统计。专利按所选日期统计，公开口径排除公开日期未知的记录。仅列有成果的年份。",
    "每人在同一篇论文中只计一次。机构取自该论文的实际署名。",
    "按成果列出无序机构对。同一机构的多名作者不会重复计数。",
    "按主题列出成果、参与角色及该成果的全部出处。来源列指成果来源，不能据此推断某条来源记载了全部角色。",
    "疑似重复需要人工复核。跨源收录表示多个来源已关联同一成果，属于正常收录。缺失提示包含可选字段。",
    "请先比对原始资料。同名不足以确认身份。证据不足时，可保留待核验或登记未匹配原因。",
    "选择表查看记录或追加数据。请先录入实体，再按编号建立联系。",
]
entities = {
    "论文": ("paper", "paper_title", "doi"),
    "专利": ("patent", "patent_title", "patent_apply_id"),
    "机构": ("institution", "inst_name", "ror"),
    "人员": ("researcher", "standard_name", "orcid"),
}


evidence_fields = {
    "论文": ("DOI", "作者、日期、载体"),
    "专利": ("申请标识", "申请人、申请日、发明人"),
    "人员": ("ORCID", "工作单位、成果、履历"),
    "机构": ("ROR", "地址、主管单位、更名记录"),
}


def check_evidence(c, kind, target, method, basis, detail, original_name):
    if not target:
        return None if not method else "保留未匹配时请只填写原因，不选择匹配方式。"
    if method not in ("标识符比对", "多字段比对", "原始资料核对"):
        return "请选择匹配方式。"
    table, name, code = entities[kind]
    c.execute(f"SELECT {name} AS label, {code} AS code FROM {table} WHERE {table}_id=%s FOR SHARE", (target,))
    row = c.fetchone()
    if not row:
        return "所选实体不存在。"
    if method == "标识符比对":
        if not row["code"] or basis.casefold() != row["code"].strip().casefold():
            return f"请填写与目标实体一致的{evidence_fields[kind][0]}，缺少标识时请选择其他方式。"
    else:
        def normalize(value):
            return re.sub(r"[\W_]+", "", unicodedata.normalize("NFKC", value or "")).casefold()

        fields = [normalize(basis), normalize(detail)]
        names = {normalize(original_name), normalize(row["label"])}
        if (len(set(fields)) < 2 or any(len(v) < 2 or v in names or
                re.fullmatch(r"(仅|只)?(凭|因|有)?(同名|重名|名称|姓名|名字|题名|标题|机构名)(相同|一样|一致|匹配|合并)?", v)
                for v in fields)):
            return "仅凭名称不能匹配。请分别填写两项比对信息，或原始资料出处和核对结果。"
    return None


@app.before_request
def protect():
    if request.path.startswith("/api/"):
        return authorize_api()
    if request.method == "POST" and (
        not session.get("token") or request.form.get("token") != session["token"]
    ):
        abort(403)
    session.setdefault("token", secrets.token_hex(20))


# Pages 只能调用指定的只读查询。令牌保留在服务进程内，和 MySQL 密码相互独立。
PAGES_ORIGIN = "https://umr127383636.github.io"
API_TOKEN = os.environ.get("TECH6_API_TOKEN") or secrets.token_urlsafe(24)
if not API_TOKEN.isascii() or len(API_TOKEN) < 20 or any(x.isspace() for x in API_TOKEN):
    raise RuntimeError("TECH6_API_TOKEN 应为至少 20 位的随机 ASCII 字符串，不含空格")


def authorize_api():
    origin = request.headers.get("Origin")
    if origin and origin != PAGES_ORIGIN and origin != request.host_url.rstrip("/"):
        return {"error": "未授权的网页来源"}, 403
    if request.method == "OPTIONS":
        return "", 204
    if request.method != "GET":
        return {"error": "接口仅支持查询"}, 405
    auth = request.headers.get("Authorization", "")
    if not secrets.compare_digest(auth.encode(), ("Bearer " + API_TOKEN).encode()):
        return {"error": "访问令牌无效，请重新连接。"}, 401


@app.after_request
def api_headers(response):
    if request.path.startswith("/api/"):
        response.headers["Cache-Control"] = "no-store"
        response.vary.add("Origin")
        if request.headers.get("Origin") == PAGES_ORIGIN:
            response.headers["Access-Control-Allow-Origin"] = PAGES_ORIGIN
            response.headers["Access-Control-Allow-Methods"] = "GET, OPTIONS"
            response.headers["Access-Control-Allow-Headers"] = "Authorization"
            if request.headers.get("Access-Control-Request-Private-Network") == "true":
                response.headers["Access-Control-Allow-Private-Network"] = "true"
    return response


def api_response(data):
    def convert(value):
        if isinstance(value, date):
            return value.isoformat()
        if isinstance(value, Decimal) and value == int(value):
            return int(value)
        return str(value)
    return app.response_class(json.dumps(data, ensure_ascii=False, default=convert),
                              mimetype="application/json")


def query_context(c):
    topics = read(c, "SELECT * FROM topic ORDER BY topic_id")
    sources = read(c, "SELECT * FROM data_source ORDER BY source_id")
    stats = read(c, """SELECT
        (SELECT COUNT(DISTINCT wid) FROM v_source WHERE kind='论文') 已溯源论文,
        (SELECT COUNT(DISTINCT wid) FROM v_source WHERE kind='专利') 已溯源专利,
        (SELECT COUNT(*) FROM researcher) 人员,
        (SELECT COUNT(*) FROM institution) 机构,
        (SELECT COUNT(*) FROM data_source) 数据源,
        (SELECT COUNT(*) FROM source_record WHERE verify_status='待核验') 待核验""")[0]
    return topics, sources, stats


@app.get("/api/query/<int:n>")
def api_query(n):
    if not 1 <= n <= 6:
        return {"error": "查询编号须为 1 至 6。"}, 404
    with connect() as db, db.cursor() as c:
        c.execute("START TRANSACTION READ ONLY")
        topics, sources, stats = query_context(c)
        try:
            results = query(c, n, {} if n == 6 else request.args)
        except ValueError:
            return {"error": "请检查日期范围、主题编号和数据源编号。"}, 400
        return api_response(dict(query=n, topics=topics, sources=sources, stats=stats,
                                 rows=results, count=len(results)))


@app.route("/")
def home():
    a = request.args
    n = a.get("n", 1, type=int)
    tab = a.get("tab", "paper")
    if not 1 <= n <= 8 or tab not in META:
        abort(404)
    with connect() as db, db.cursor() as c:
        topics, sources, stats = query_context(c)
        choices = {}
        if n <= 6:
            try:
                rows = query(c, n, {} if n == 6 else a)
            except ValueError:
                flash("请检查日期范围与筛选参数")
                rows = []
        elif n == 7:
            rows = read(
                c,
                "SELECT * FROM v_review ORDER BY target_id IS NULL DESC,source_locator DESC",
            )
            for kind, (t, name, code) in entities.items():
                choices[kind] = read(
                    c, f"SELECT {t}_id id,{name} label,{code} code FROM {t} ORDER BY 1"
                )
        else:
            rows = read(c, f"SELECT * FROM {tab} ORDER BY 1 DESC LIMIT 200")
        return render_template(
            "index.html",
            n=n,
            a=a,
            tab=tab,
            topics=topics,
            sources=sources,
            stats=stats,
            choices=choices,
            rows=rows,
            titles=titles,
            notes=notes,
            meta=META,
            add_fields=ADD_FIELDS[tab],
            object_types=entities.keys(),
            max_int=MAX_INT,
            evidence_fields=evidence_fields,
        )


@app.post("/review")
def review():
    f = request.form
    with connect() as db, db.cursor() as c:
        rid = f.get("id", type=int)
        target = f.get("target", type=int)
        basis = f.get("basis", "").strip()
        if (
            not rid
            or not 1 <= rid <= MAX_INT
            or target is None
            or not 0 <= target <= MAX_INT
        ):
            abort(400)
        if not 1 <= len(basis) <= 500:
            flash("请填写核验依据或未匹配原因，最多 500 个字符。")
            return redirect(url_for("home", n=7))
        r = read(
            c,
            """SELECT object_type,verify_status,original_name FROM source_record
   WHERE source_locator=%s AND paper_id IS NULL AND patent_id IS NULL
   AND researcher_id IS NULL AND institution_id IS NULL FOR UPDATE""",
            (rid,),
        )
        if not r or r[0]["verify_status"] != f.get("previous", "待核验"):
            abort(409)
        if r[0]["verify_status"] == "已核验" and not target:
            abort(409)
        kind = r[0]["object_type"]
        method = f.get("method", "").strip() or None
        detail = f.get("detail", "").strip()
        error = check_evidence(c, kind, target, method, basis, detail, r[0]["original_name"])
        if method in ("多字段比对", "原始资料核对"):
            basis = f"{basis}；{detail}"
            if len(basis) > 500:
                error = "两项核验依据合计不能超过 499 个字符。"
        if error:
            flash(error)
            return redirect("/?n=7")
        col = entities[kind][0] + "_id"
        c.execute(
            f"UPDATE source_record SET verify_status='已核验',verify_basis=%s,verify_method=%s,{col}=%s WHERE source_locator=%s",
            (basis, method, target or None, rid),
        )
        db.commit()
    flash("核验结果已保存")
    return redirect("/?n=7")


@app.post("/add")
def add():
    tab = request.form.get("tab")
    if tab not in META:
        abort(400)
    data = {}
    for field in ADD_FIELDS[tab]:
        k, label = field["name"], field["label"]
        value = request.form.get(k, "").strip() or None
        data[k] = value
        if value is None:
            if field["required"]:
                flash(f"请填写{label}。")
                return redirect(url_for("home", n=8, tab=tab))
            continue
        if field["maxlength"] and len(value) > field["maxlength"]:
            flash(f"{label}最多允许 {field['maxlength']} 个字符。")
            return redirect(url_for("home", n=8, tab=tab))
        if field["type"] == "date" and not valid_date(value):
            flash(f"请检查{label}，日期格式为 YYYY-MM-DD。")
            return redirect(url_for("home", n=8, tab=tab))
        if field["type"] == "number" and (
            not value.isascii()
            or not value.isdecimal()
            or len(value) > 10
            or not 1 <= int(value) <= MAX_INT
        ):
            flash(f"{label}须为 1 到 {MAX_INT} 的整数。")
            return redirect(url_for("home", n=8, tab=tab))
        if k == "object_type" and value not in entities:
            abort(400)
    if tab == "source_record":
        data["verify_status"] = "待核验"
    with connect() as db, db.cursor() as c:
        c.execute(
            f"INSERT INTO {tab} ({','.join(data)}) VALUES ({','.join(['%s']*len(data))})",
            list(data.values()),
        )
        db.commit()
    flash("已新增记录")
    return redirect(url_for("home", n=8, tab=tab))


@app.get("/api/detail/<kind>/<int:wid>", endpoint="api_detail")
@app.get("/detail/<kind>/<int:wid>")
def detail(kind, wid):
    if kind not in ["论文", "专利"] or not 1 <= wid <= MAX_INT:
        abort(404)
    t = entities[kind][0]
    with connect() as db, db.cursor() as c:
        if request.endpoint == "api_detail":
            c.execute("START TRANSACTION READ ONLY")
        main = read(c, f"SELECT * FROM {t} WHERE {t}_id=%s", (wid,)) or abort(404)
        info = {
            "基本信息": [{desc: main[0][k] for k, _, _, desc in META[t][1]}],
            "关联角色": read(
                c,
                "SELECT relation_name 角色,author_order 位次,e.researcher_id 人员编号,standard_name 标准姓名,signature 原署名,institution_id 机构编号,inst_name 署名或申请机构 FROM v_edges e LEFT JOIN researcher USING(researcher_id) LEFT JOIN institution USING(institution_id) LEFT JOIN paper_writer a ON e.kind='论文' AND e.wid=a.paper_id AND e.researcher_id=a.researcher_id WHERE kind=%s AND wid=%s ORDER BY author_order,relation_name,e.researcher_id,institution_id",
                (kind, wid),
            ),
            "技术主题": read(
                c,
                "SELECT topic_name 主题,topic_desc 描述 FROM v_topic JOIN topic USING(topic_id) WHERE kind=%s AND wid=%s",
                (kind, wid),
            ),
            "关键词": read(
                c,
                f"SELECT std_keyword 关键词,word_freq 词频 FROM {t}_keyword JOIN keyword USING(keyword_id) WHERE {t}_id=%s",
                (wid,),
            ),
            "来源追溯": read(
                c,
                f"SELECT source_locator 定位符,data_source_name 来源,inner_record_id 源内编号,original_name 原名,original_content 原文,collect_batch 批次,source_url 网址,verify_method 核验方式,verify_basis 依据 FROM v_review WHERE {t}_id=%s",
                (wid,),
            ),
        }
        if t == "paper":
            info["原始署名机构"] = read(
                c,
                "SELECT researcher_id 人员编号,raw_name 原始机构名 FROM paper_raw_affiliation WHERE paper_id=%s",
                (wid,),
            )
        if request.endpoint == "api_detail":
            return api_response(dict(title=main[0][entities[kind][1]], info=info))
        return render_template(
            "detail.html", info=info, title=main[0][entities[kind][1]]
        )


@app.errorhandler(pymysql.MySQLError)
def conflict(err):
    if request.path.startswith("/api/"):
        return {"error": "数据库查询失败，请检查 MySQL 连接、表结构及查询权限。"}, 503
    if request.endpoint == "review" and err.args[0] == 1644:
        flash("核验未保存，请检查目标实体及其标识符。")
        return redirect(url_for("home", n=7))
    if request.method == "POST" and err.args[0] in (
        1062,
        1048,
        1452,
        3819,
        1265,
        1406,
        1292,
        1366,
        1264,
    ):
        flash(
            "保存失败，请检查重复标识、必填字段、日期、位次或关联编号。MySQL "
            + str(err.args[0])
        )
        return redirect(
            url_for("home", n=8, tab=request.form["tab"])
            if "tab" in request.form
            else "/?n=7"
        )
    raise err


if __name__ == "__main__":
    if "DB_PASSWORD" not in os.environ:
        os.environ["DB_PASSWORD"] = getpass.getpass("MySQL password: ")
    if "--init" in sys.argv:
        install("--demo" in sys.argv and "--empty" not in sys.argv)
    else:
        with connect() as db, db.cursor() as c:
            if not read(c, """SELECT 1 FROM information_schema.table_constraints
                    WHERE table_schema=DATABASE() AND table_name='source_record'
                    AND constraint_name='chk_source_evidence' AND enforced='YES'""") or not read(
                    c, "SHOW COLUMNS FROM v_review LIKE 'verify_method'") or missing_objects(c):
                raise SystemExit("请先备份原库，按 README 运行 upgrade.py 升级。不要重新初始化。")
        if not os.environ.get("TECH6_API_TOKEN"):
            print("GitHub Pages 本次连接令牌（仅供授权成员使用）", API_TOKEN, flush=True)
        app.run(host="127.0.0.1", port=8080, debug=False)
