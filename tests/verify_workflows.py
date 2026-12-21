"""在原始样例库上运行。使用单个测试事务，所有增删改均回滚。"""

import getpass
import os
from contextlib import nullcontext
from unittest.mock import patch

from werkzeug.datastructures import MultiDict
from app import app
from db import connect, query, read
from workflows import grouped, revision


def check(value, label):
    if not value:
        raise AssertionError(label)
    print("PASS", label)


def run(c):
    def one(statement):
        return read(c, statement)[0]

    check(
        len(query(c, 1, dict(kind="论文", person=1, org=2, kw=1, code="demo.01"))) == 1,
        "组合筛选",
    )
    check(not query(c, 1, dict(kind="专利", kw=3)), "同号论文不混入专利")
    check(
        [x["编号"] for x in query(c, 1, dict(kind="论文", person=4))] == [4],
        "同名人员区分",
    )
    check(len(grouped(4, query(c, 4, {}))) == 3, "三对合作机构")
    cross = query(c, 5, {})
    check(len(grouped(5, cross)) == 9 and len(cross) == 39, "九项成果保留完整明细")
    check(len(grouped(5, cross, "multi")) == 2, "多来源去重")
    check(len(grouped(5, cross, "single")) == 7, "单来源去重")
    client = app.test_client()
    client.get("/")
    with client.session_transaction() as s:
        token = s["token"]
    check(client.get("/?n=7&rid=36").text.count('action="/review"') == 1, "核验定位")
    check(client.post("/paper/new").status_code == 403, "联合录入拒绝无令牌请求")
    form = MultiDict(
        dict(
            token=token,
            title="教学测试",
            day="2025-03-01",
            author="1",
            signature_1="Lin",
            topic="1",
            kw="1",
            source="2",
            inner="P1",
            original="原题",
        )
    )
    form.setlist("org_1", ["1", "2"])
    form.add("author", "2")
    form["signature_2"] = "陈晨"
    failure = client.post("/paper/new", data=form)
    check(
        "整笔录入已回滚" in failure.text
        and one("SELECT COUNT(*) n FROM paper")["n"] == 6,
        "最后一步源编号冲突，整笔回滚",
    )
    form["inner"] = "demo-workflow-888"
    success = client.post("/paper/new", data=form)
    check(success.status_code == 302, "联合录入成功")
    pid = one("SELECT paper_id FROM paper WHERE paper_title='教学测试'")["paper_id"]
    check(
        [
            one(f"SELECT COUNT(*) n FROM {table} WHERE paper_id={pid}")["n"]
            for table in (
                "paper_writer",
                "paper_affiliation",
                "paper_topic",
                "paper_keyword",
            )
        ]
        == [2, 2, 1, 1],
        "多作者、多机构与主题关键词关联",
    )
    source = one("SELECT * FROM v_review WHERE inner_record_id='demo-workflow-888'")
    check(
        source["match_state"] == "待核验" and source["target_id"] is None,
        "不自动匹配来源",
    )
    client.post(
        "/review",
        data=dict(
            token=token, id=source["source_locator"], target=pid,
            method="多字段比对", basis="作者 Lin", detail="发表日期 2025-03-01"
        ),
    )
    check(len(query(c, 1, dict(src=2, q="教学测试"))) == 1, "核验后出现在来源筛选中")
    uri = f"/manage/论文/{pid}"
    version = revision(one(f"SELECT * FROM paper WHERE paper_id={pid}"))
    data = dict(token=token, version=version, action="delete", confirm=f"论文{pid}")
    check("禁止删除" in client.post(uri, data=data).text, "有关联时外键阻止删除")
    # 此次回滚包括测试事务内此前写入，后续只使用原始样例。
    version = revision(one("SELECT * FROM paper WHERE paper_id=1"))
    data = dict(
        token=token,
        version=version,
        action="save",
        paper_title="测试修订",
        publish_date="2025-03-01",
    )
    check(
        client.post("/manage/论文/1", data=data).status_code == 302
        and one("SELECT paper_title FROM paper WHERE paper_id=1")["paper_title"]
        == "测试修订",
        "修改基本信息",
    )
    data["paper_title"] = "不应覆盖"
    # 模拟已提交的前一请求，仅回滚本次过期提交。
    c.execute("SAVEPOINT before_stale")
    with patch.object(
        c.connection,
        "rollback",
        lambda: c.execute("ROLLBACK TO SAVEPOINT before_stale"),
    ):
        client.post("/manage/论文/1", data=data)
    check(
        one("SELECT paper_title FROM paper WHERE paper_id=1")["paper_title"]
        == "测试修订",
        "过期表单不覆盖",
    )
    c.execute(
        "INSERT INTO paper(paper_title,publish_date) VALUES('孤立测试','2025-01-01')"
    )
    pid = c.lastrowid
    version = revision(one(f"SELECT * FROM paper WHERE paper_id={pid}"))
    data = dict(token=token, version=version, action="delete", confirm=f"论文{pid}")
    client.post(f"/manage/论文/{pid}", data=data)
    check(
        not read(c, f"SELECT * FROM paper WHERE paper_id={pid}"),
        "确认删除未被引用的记录",
    )


if __name__ == "__main__":
    if "DB_PASSWORD" not in os.environ:
        os.environ["DB_PASSWORD"] = getpass.getpass("MySQL password: ")
    app.testing = True
    with connect() as db, db.cursor() as c:
        # Flask 各请求复用测试连接，屏蔽提交，保留真实的约束和回滚。
        with patch("app.connect", lambda: nullcontext(db)), patch(
            "workflows.connect", lambda: nullcontext(db)
        ), patch.object(db, "commit"):
            try:
                run(c)
            finally:
                db.rollback()
