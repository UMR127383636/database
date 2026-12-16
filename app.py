"""第六组 · 生成式人工智能成果库。仅在本机运行。"""

import os, json, secrets, getpass, sys
from pathlib import Path
from datetime import date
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
from pymysql.cursors import DictCursor

ROOT = Path(__file__).resolve().parent
META = json.loads((ROOT / "schema.json").read_text(encoding="utf8"))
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
    "全库扫描。疑似重复需人工复核，缺失提示包含允许缺失的字段。",
    "核验前请检查原文和标识。同名不足以认定为同一实体。",
    "选择表查看记录或追加数据。请先录入实体，再按编号建立联系。",
]
entities = {
    "论文": ("paper", "paper_title", "doi"),
    "专利": ("patent", "patent_title", "patent_apply_id"),
    "机构": ("institution", "inst_name", "ror"),
    "人员": ("researcher", "standard_name", "orcid"),
}


def connect(init=False):
    return pymysql.connect(
        host=os.getenv("DB_HOST", "127.0.0.1"),
        port=int(os.getenv("DB_PORT", "3306")),
        user=os.getenv("DB_USER", "root"),
        password=os.getenv("DB_PASSWORD", ""),
        database=None if init else "tech6",
        charset="utf8mb4",
        collation="utf8mb4_unicode_ci",
        cursorclass=DictCursor,
        init_command="SET SESSION sql_mode='STRICT_TRANS_TABLES,NO_ZERO_DATE,NO_ZERO_IN_DATE,ONLY_FULL_GROUP_BY,NO_ENGINE_SUBSTITUTION',SESSION group_concat_max_len=1048576,SESSION foreign_key_checks=1,SESSION unique_checks=1",
    )


def sql(name):
    return (ROOT / "sql" / name).read_text(encoding="utf8")


def install(demo):
    with connect(True) as db, db.cursor() as c:
        c.execute("SHOW DATABASES LIKE 'tech6'")
        if c.fetchone():
            raise SystemExit("tech6 已存在，已停止初始化，未修改原库。")
        for name in ["01_schema.sql", "03_views.sql"] + (
            ["02_demo.sql"] if demo else []
        ):
            for stmt in sql(name).split(";"):
                if stmt.strip():
                    c.execute(stmt)
        db.commit()
        print("tech6 初始化完成")


def query(c, n, a):
    d1, d2 = a.get("d1", ""), a.get("d2", "")
    for d in (d1, d2):
        if d and date.fromisoformat(d).isoformat() != d:
            raise ValueError("日期格式错误")
    if d1 and d2 and d1 > d2:
        raise ValueError("起始日不能晚于结束日")
    c.execute(
        "SET @q=%s,@topic=%s,@src=%s,@d1=%s,@d2=%s,@clock=%s",
        (
            a.get("q", "").strip(),
            int(a.get("topic") or 0),
            int(a.get("src") or 0),
            d1,
            d2,
            "公开" if a.get("clock") == "公开" else "申请",
        ),
    )
    statement = sql(f"Q{n}.sql")
    c.execute(statement[statement.index("WITH ") :])
    return c.fetchall()


def read(c, s, args=None):
    c.execute(s, args)
    return c.fetchall()


@app.before_request
def protect():
    if request.method == "POST" and (
        not session.get("token") or request.form.get("token") != session["token"]
    ):
        abort(403)
    session.setdefault("token", secrets.token_hex(20))


@app.route("/")
def home():
    a = request.args
    n = a.get("n", 1, type=int)
    tab = a.get("tab", "paper")
    if not 1 <= n <= 8 or tab not in META:
        abort(404)
    with connect() as db, db.cursor() as c:
        topics = read(c, "SELECT * FROM topic ORDER BY topic_id")
        sources = read(c, "SELECT * FROM data_source ORDER BY source_id")
        stats = read(
            c,
            "SELECT (SELECT COUNT(*) FROM paper) 论文,(SELECT COUNT(*) FROM patent) 专利,(SELECT COUNT(*) FROM researcher) 人员,(SELECT COUNT(*) FROM institution) 机构,(SELECT COUNT(*) FROM source_record WHERE verify_status='待核验') 待核验",
        )[0]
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
            or rid < 1
            or target is None
            or not 0 <= target <= 2147483647
            or not 1 <= len(basis) <= 500
        ):
            abort(400)
        r = read(
            c,
            """SELECT object_type,verify_status FROM source_record
   WHERE source_locator=%s AND paper_id IS NULL AND patent_id IS NULL
   AND researcher_id IS NULL AND institution_id IS NULL FOR UPDATE""",
            (rid,),
        )
        if not r or r[0]["verify_status"] != f.get("previous", "待核验"):
            abort(409)
        if r[0]["verify_status"] == "已核验" and not target:
            abort(409)
        col = entities[r[0]["object_type"]][0] + "_id"
        c.execute(
            f"UPDATE source_record SET verify_status='已核验',verify_basis=%s,{col}=%s WHERE source_locator=%s",
            (basis, target or None, rid),
        )
        db.commit()
    flash("核验结果已保存")
    return redirect("/?n=7")


@app.post("/add")
def add():
    tab = request.form.get("tab")
    if tab not in META:
        abort(400)
    data = {
        k: request.form.get(k, "").strip() or None
        for k, *_ in META[tab][1]
        if k not in ["source_locator"] and not (k == META[tab][2] and "," not in k)
    }
    if tab == "source_record":
        data.update(
            verify_status="待核验",
            paper_id=None,
            patent_id=None,
            institution_id=None,
            researcher_id=None,
            verify_basis=None,
        )
    for k, typ, req, _ in META[tab][1]:
        value = data.get(k)
        if value is None:
            continue
        if typ == "INT" and (
            not value.isascii()
            or not value.isdecimal()
            or len(value) > 10
            or int(value) < 1
        ):
            flash("编号、作者位次和词频必须为正整数")
            return redirect(url_for("home", n=8, tab=tab))
        if k == "object_type" and value not in entities:
            abort(400)
    with connect() as db, db.cursor() as c:
        c.execute(
            f"INSERT INTO {tab} ({','.join(data)}) VALUES ({','.join(['%s']*len(data))})",
            list(data.values()),
        )
        db.commit()
    flash("已新增记录")
    return redirect(url_for("home", n=8, tab=tab))


@app.get("/detail/<kind>/<int:wid>")
def detail(kind, wid):
    if kind not in ["论文", "专利"]:
        abort(404)
    t = entities[kind][0]
    with connect() as db, db.cursor() as c:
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
                f"SELECT source_locator 定位符,data_source_name 来源,inner_record_id 源内编号,original_name 原名,original_content 原文,collect_batch 批次,source_url 网址,verify_basis 依据 FROM v_review WHERE {t}_id=%s",
                (wid,),
            ),
        }
        if t == "paper":
            info["原始署名机构"] = read(
                c,
                "SELECT researcher_id 人员编号,raw_name 原始机构名 FROM paper_raw_affiliation WHERE paper_id=%s",
                (wid,),
            )
        return render_template(
            "detail.html", info=info, title=main[0][entities[kind][1]]
        )


@app.errorhandler(pymysql.MySQLError)
def conflict(err):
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
        install("--empty" not in sys.argv)
    else:
        app.run(host="127.0.0.1", port=5060, debug=False)
