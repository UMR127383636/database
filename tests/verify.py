"""在原始演示数据上执行。约束测试中的 DML 均回滚。"""

from html.parser import HTMLParser
from app import *


class AddForm(HTMLParser):
    """按浏览器实际收到的 HTML 提取 /add 的字段及限制。"""
    def __init__(self, html):
        super().__init__()
        self.fields = {}
        self.active = False
        self.feed(html)

    def handle_starttag(self, tag, attrs):
        attrs = dict(attrs)
        if tag == "form":
            self.active = attrs.get("action") == "/add" and attrs.get("method") == "post"
        if self.active and tag in ("input", "select") and attrs.get("type") != "hidden":
            self.fields[attrs["name"]] = attrs

    def handle_endtag(self, tag):
        if tag == "form":
            self.active = False

if "DB_PASSWORD" not in os.environ:
    os.environ["DB_PASSWORD"] = getpass.getpass("MySQL password: ")
count = 0


def ok(test, name):
    global count
    if not test:
        raise AssertionError(name)
    count += 1
    print(f"{count:02} PASS  {name}")


with connect() as db, db.cursor() as c:
    print(read(c, "SELECT VERSION() AS version")[0]["version"])

    def q(n, **a):
        return query(c, n, a)

    ok(
        len(read(c, "SHOW FULL TABLES WHERE Table_type='BASE TABLE'")) == 20,
        "20 张基本表",
    )
    ok(len(q(1)) == 10, "Q1 同一成果多来源仅一行")
    ok(
        len(q(1, q="检索", topic=1, src=2, d1="2023-01-01", d2="2023-12-31")) == 1,
        "Q1 标题、主题、来源和时间组合",
    )
    ok(len(q(1, q="' OR 1=1 --")) == 0, "检索按字面匹配")
    ok([int(r["专利数"]) for r in q(2)] == [1, 1, 2, 0], "Q2 申请年统计")
    ok(
        [int(r["专利数"]) for r in q(2, clock="公开")] == [0, 1, 1, 1],
        "Q2 公开年统计排除未公开",
    )
    ok(sum(r["论文数"] for r in q(2, topic=1)) == 3, "多主题只计一次")
    ok(
        q(3, topic=1)[0]["发文量"] == 3 and q(3)[0]["发文量"] == 4,
        "Q3 一人多机构、跨论文变更机构",
    )
    ok(len([r for r in q(3) if r["研究人员"] == "陈晨"]) == 2, "同名作者未自动合并")
    ok(len(q(4)) == 5 and len(q(4, topic=1)) == 4, "Q4 论文与专利合作配对去重")
    ok(
        {r["关系"] for r in q(5, topic=1)} == {"撰写", "发明", "个人申请", "机构申请"},
        "Q5 角色分离",
    )
    ok(len({r["来源"] for r in q(5, topic=1)}) == 3, "Q5 三个来源")
    ok(
        {
            "疑似重复机构",
            "疑似重复论文",
            "待核验",
            "已核验未匹配",
            "论文缺少字段",
            "专利缺少字段",
            "缺少署名机构",
        }
        <= {r["问题"] for r in q(6)},
        "Q6 质量问题类别",
    )
    ok(
        len(read(c, "SELECT * FROM paper_raw_affiliation WHERE paper_id=1")) == 2,
        "多值原始署名",
    )
    ok(len(read(c, "SELECT * FROM paper WHERE doi IS NULL")) >= 2, "允许多个未知 DOI")
    ok(
        len(read(c, "SELECT * FROM source_record WHERE inner_record_id='P1'")) == 2,
        "不同来源可复用内部编号",
    )
    ok(
        len(q(6)) == 13 and sum(row["问题"] == "疑似重复机构" for row in q(6)) == 1,
        "Q6 全名与简称同时命中只报告一次",
    )
    ok(
        {r["主题"] for r in q(5, topic=1)} == {"检索增强生成"},
        "Q5 多主题记录只返回所选主题",
    )
    ok(
        {r["类别"] for r in q(5, topic=1) if r["编号"] == 1} == {"论文", "专利"},
        "Q5 同号论文与专利分别关联",
    )
    ok(
        all((r["类别"] == "论文") == (r["关系"] == "撰写") for r in q(5)),
        "Q5 防止同编号跨成果类型错误关联",
    )
    ok(
        {r["来源"] for r in q(5, topic=1, src=1) if r["编号"] == 1}
        == {"学术文献库", "实验室汇交"},
        "Q5 筛选来源后保留成果的全部出处",
    )
    ok(
        len(q(1, d1="2023-05-01", d2="2023-05-01")) == 2,
        "Q1 日期包含首尾边界，不按题名自动合并",
    )
    ok(not q(1, q="生成结果溯源", clock="公开"), "Q1 公开口径排除无公开日的申请")
    ok(all(x["机构甲"] != x["机构乙"] for x in q(4)), "Q4 排除同机构自配对")
    ok(
        len({(x["机构甲"], x["机构乙"], x["合作类型"], x["成果编号"]) for x in q(4)})
        == 5,
        "Q4 按成果保留合作且无重复",
    )
    ok(
        len(
            {
                x["合作类型"]
                for x in q(4)
                if "北辰大学" in x["机构甲"] + x["机构乙"]
                and "云岚" in x["机构甲"] + x["机构乙"]
            }
        )
        == 2,
        "Q4 同一机构对保留两种合作",
    )
    ok(
        len(
            read(
                c,
                "SELECT * FROM data_source WHERE coverage_year IS NOT NULL AND coverage_doc_type IS NOT NULL AND coverage_region IS NOT NULL",
            )
        )
        == 3,
        "三个来源均标明统计范围",
    )
    ok(
        len(read(c, "SELECT * FROM v_review WHERE target_id IS NULL")) == 3,
        "两条待核验与一条核验未匹配",
    )
    ok(
        len(
            read(
                c, "SELECT * FROM v_review WHERE source_url IS NOT NULL AND paper_id=1"
            )
        )
        == 1,
        "来源网址可追溯",
    )
    form_columns = {}
    for name, (_, fields, pk, unique, checks, refs) in META.items():
        columns = read(c, f"SHOW FULL COLUMNS FROM {name}")
        form_columns[name] = [col for col in columns if "auto_increment" not in col["Extra"]
                              and not (name == "source_record" and col["Field"] in {
                                  "verify_status", "verify_basis", "verify_method", "paper_id",
                                  "patent_id", "researcher_id", "institution_id"})]
        ok(
            [(x["Field"], x["Null"], x["Comment"]) for x in columns]
            == [
                (k, "YES" if nullable == "可空" else "NO", desc)
                for k, typ, nullable, desc in fields
            ]
            and ",".join(x["Field"] for x in columns if x["Key"] == "PRI") == pk,
            name + " 与字典的字段、可空性、注释和主键一致",
        )
    cases = [
        (
            "重复公告号",
            "UPDATE patent SET public_notice_no='DEMO-N01' WHERE patent_id=3",
            1062,
        ),
        (
            "重复申请标识",
            "UPDATE patent SET patent_apply_id='DEMO-A01' WHERE patent_id=2",
            1062,
        ),
        (
            "公开早于申请",
            "UPDATE patent SET public_date='2021-01-01' WHERE patent_id=1",
            3819,
        ),
        ("重复 DOI", "UPDATE paper SET doi='10.0000/demo.01' WHERE paper_id=2", 1062),
        (
            "重复 ORCID",
            "UPDATE researcher SET orcid='DEMO-R01' WHERE researcher_id=2",
            1062,
        ),
        (
            "重复 ROR",
            "UPDATE institution SET ror='DEMO-I01' WHERE institution_id=2",
            1062,
        ),
        ("空白题名", "UPDATE paper SET paper_title='  ' WHERE paper_id=1", 3819),
        (
            "重复来源内编号",
            "UPDATE source_record SET inner_record_id='P1' WHERE source_locator=31",
            1062,
        ),
        (
            "类型错配",
            "UPDATE source_record SET institution_id=NULL,paper_id=1 WHERE source_locator=33",
            3819,
        ),
        (
            "多实体同时匹配",
            "UPDATE source_record SET paper_id=1 WHERE source_locator=33",
            3819,
        ),
        (
            "待核验预先匹配",
            "UPDATE source_record SET institution_id=1 WHERE source_locator=34",
            3819,
        ),
        (
            "未说明核验结果",
            "UPDATE source_record SET verify_status='已核验' WHERE source_locator=34",
            3819,
        ),
        (
            "非法类别",
            "UPDATE source_record SET object_type='其他' WHERE source_locator=34",
            1265,
        ),
        (
            "非法状态",
            "UPDATE source_record SET verify_status='通过' WHERE source_locator=34",
            1265,
        ),
        ("非作者署名", "INSERT INTO paper_affiliation VALUES(1,5,1)", 1452),
        ("非作者原始署名", "INSERT INTO paper_raw_affiliation VALUES(1,5,'院')", 1452),
        ("重复位次", "INSERT INTO paper_writer VALUES(1,5,1,'刘可')", 1062),
        ("零位次", "INSERT INTO paper_writer VALUES(1,5,0,'刘可')", 3819),
        ("重复主题关联", "INSERT INTO paper_topic VALUES(1,1)", 1062),
        ("负数词频", "INSERT INTO paper_keyword VALUES(1,3,-1)", 3819),
        ("零词频", "INSERT INTO patent_keyword VALUES(1,2,0)", 3819),
        ("删除被引用论文", "DELETE FROM paper WHERE paper_id=1", 1451),
    ]
    for label, stmt, errno in cases:
        try:
            c.execute(stmt)
        except pymysql.MySQLError as e:
            ok(e.args[0] == errno, label + f" 被拒绝 ({e.args[0]})")
        else:
            raise AssertionError(label)
    c.execute("UPDATE paper SET doi='corrected' WHERE paper_id=1")
    ok(
        len(read(c, "SELECT * FROM paper_writer WHERE paper_id=1")) == 2,
        "修改自然标识后联系仍有效",
    )
    c.execute(
        "UPDATE source_record SET verify_status='已核验',verify_basis='DEMO-I01',verify_method='标识符比对',institution_id=1 WHERE source_locator=34"
    )
    ok(
        read(c, "SELECT match_state FROM v_review WHERE source_locator=34")[0][
            "match_state"
        ]
        == "已匹配",
        "核验后关联实体",
    )
    db.rollback()
app.testing = True
cl = app.test_client()
for n in range(1, 9):
    ok(cl.get("/?n=" + str(n)).status_code == 200, titles[n - 1] + " 页面")
for k in ("论文", "专利"):
    ok(cl.get("/detail/" + k + "/1").status_code == 200, k + "详情")
ok(cl.post("/review").status_code == 403, "拒绝无令牌写请求")
for tab in META:
    resp = cl.get("/", query_string={"n": 8, "tab": tab})
    ok(resp.status_code == 200, "数据维护表单 " + tab)
    fields = AddForm(resp.text).fields
    cols = form_columns[tab]
    ok(list(fields) == [col["Field"] for col in cols]
       and all(("required" in fields[col["Field"]]) == (col["Null"] == "NO")
               for col in cols)
       and all(fields[col["Field"]].get("maxlength") == col["Type"][8:-1]
               for col in cols if col["Type"].startswith("varchar("))
       and all(fields[col["Field"]].get("max") == "2147483647"
               for col in cols if col["Type"].startswith("int")),
       tab + " 网页可写列、必填项与长度范围符合 MySQL")
ok(cl.get("/static/review.js").status_code == 200 and "/static/review.js" in cl.get("/?n=7").text,
   "来源核验页加载联动脚本")
trend = cl.get("/", query_string=dict(n=2, topic=1, src=2, q="跨模态", clock="公开", d1="2025-01-01"))
ok("2025</td>" in trend.text and "1 条记录" in trend.text and "2024</td>" not in trend.text,
   "Q2 页面按主题、来源、标题、日期和公开口径返回结果")
ok("请检查日期" in cl.get("/?n=2&topic=2147483648").text, "Q2 拦截超出存储过程范围的主题编号")
ok("仅保留原始机构名" in cl.get("/?n=6").text, "质量提示区分原始署名与规范署名")
ok(
    "北辰大" in cl.get("/detail/论文/4").text
    and "实验室汇交" in cl.get("/detail/论文/4").text,
    "无主题论文仍能追溯原始机构与来源",
)
ok(
    "请检查日期" in cl.get("/?n=1&d1=2025-01-01&d2=2024-01-01").text,
    "拦截倒置的日期区间",
)
with cl.session_transaction() as state:
    token = state["token"]
for tab, fields, expected in [
    ("paper", dict(paper_title="   ", publish_date="2025-01-01"), "请填写论文标题"),
    ("paper", dict(paper_title="标题", publish_date="2025-02-29"), "请检查发表日期"),
    ("institution", dict(inst_name="大"*256), "最多允许 255 个字符"),
    ("paper_topic", dict(paper_id="2147483648",topic_id="1"), "须为 1 到 2147483647 的整数"),
]:
    resp = cl.post("/add", data=dict(token=token, tab=tab, **fields), follow_redirects=True)
    ok(expected in resp.text, tab + " 表单后端拦截 " + expected)
ok(
    cl.post(
        "/review", data=dict(token=token, id="bad", target="1", basis="样例")
    ).status_code
    == 400,
    "核验编号非法时拒绝请求",
)
ok(
    cl.post(
        "/review", data=dict(token=token, id=30, target=1, basis="样例")
    ).status_code
    == 409,
    "防止已关联来源被重复提交",
)
ok(
    cl.post(
        "/review",
        data=dict(token=token, id=35, target=1, basis="样例", previous="待核验"),
    ).status_code
    == 409,
    "防止过期表单覆盖核验状态",
)
for method, basis, detail, msg in [
    ("", "仅名称相同", "", "请选择匹配方式"),
    ("标识符比对", "DEMO-I02", "", "与目标实体一致"),
    ("多字段比对", "仅名称相同", "名称相同", "仅凭名称"),
    ("原始资料核对", "北辰大", "", "仅凭名称"),
]:
    resp = cl.post("/review", data=dict(token=token, id=34, target=1, method=method,
                   basis=basis, detail=detail), follow_redirects=True)
    ok(msg in resp.text, "拒绝不充分匹配 " + (method or "无方式"))
with connect() as db, db.cursor() as c:
    ok(read(c, "SELECT match_state FROM v_review WHERE source_locator=34")[0]["match_state"]=="待核验", "无效匹配不改变核验状态")
    ok(check_evidence(c,"机构",1,"标识符比对","DEMO-I01","","北辰大") is None, "机构标识符一致")
    ok(check_evidence(c,"机构",1,"多字段比对","地址一致","更名记录一致","北辰大") is None, "多字段比对")
    ok(check_evidence(c,"机构",1,"原始资料核对","学校更名公告","校址及历史名称一致","北辰大") is None, "核对原始资料")
    ok(check_evidence(c,"机构",0,None,"仅名称相同","","北辰大") is None, "证据不足可登记未匹配")
    ok(check_evidence(c,"人员",2,"标识符比对","DEMO-R01","","陈晨") is not None, "缺少 ORCID 时禁止按标识匹配")
print("通过", count, "项")
