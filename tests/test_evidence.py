"""在独立的演示库测试 /review。使用真实 MySQL 事务，拦截提交并逐例回滚。"""

import getpass
import os
import unittest
from contextlib import nullcontext
from unittest.mock import patch

from app import app
from db import connect, read
from evidence import fields, verify_evidence


class ReviewTest(unittest.TestCase):
    def setUp(self):
        if "DB_PASSWORD" not in os.environ:
            os.environ["DB_PASSWORD"] = getpass.getpass("MySQL password: ")
        db = connect()
        self.addCleanup(db.close)
        self.addCleanup(db.rollback)
        self.cursor = db.cursor()
        self.addCleanup(self.cursor.close)
        connection = patch("app.connect", return_value=nullcontext(db))
        connection.start()
        self.addCleanup(connection.stop)
        commit = patch.object(db, "commit")
        self.commit = commit.start()
        self.addCleanup(commit.stop)
        self.client = app.test_client()
        with self.client.session_transaction() as session:
            session["token"] = "test-review"

    def state(self, rid):
        return read(self.cursor, """SELECT match_state, target_id, verify_method, verify_basis
                     FROM v_review WHERE source_locator=%s""", (rid,))[0]

    def submit(self, rid=35, target=2, first="署名机构", value="云岚研究院",
               second="发表论文题名", other="低资源场景下的检索增强生成",
               method="多字段比对", error=None):
        before = self.state(rid)
        self.commit.reset_mock()
        data = dict(id=rid, token="test-review", target=target, field1=first, basis=value,
                    field2=second, detail=other, method=method,
                    previous="已核验" if rid == 35 else "待核验")
        result = self.client.post("/review", data=data, follow_redirects=True)
        self.assertEqual(result.status_code, 200)
        after = self.state(rid)
        if error:
            self.assertIn(error, result.text)
            self.commit.assert_not_called()
            self.assertEqual(after, before)
        else:
            self.commit.assert_called_once()
            self.assertIn("核验结果已保存", result.text)
            self.assertEqual(after["target_id"], target or None)
            self.assertEqual(after["verify_method"], method or None)
        return after

    def test_all_evidence_paths(self):
        # 每项均使用演示库中目标的已知值，覆盖每一条关联查询。
        examples = {
            "论文": (1, {"发表日期": "2023-05-01", "发表载体": "智能计算学报",
                       "作者署名": "Yao Lin", "署名机构": "云岚研究院"}),
            "专利": (1, {"申请日期": "2023-09-01", "公开日期": "2024-02-10",
                       "公开公告号": "DEMO-N01", "发明人": "林遥",
                       "个人申请人": "周宁", "机构申请人": "北辰大学"}),
            "人员": (2, {"署名机构": "云岚研究院", "发表论文题名": "低资源场景下的检索增强生成",
                       "发明专利申请号": "DEMO-A01", "个人申请的专利申请号": "DEMO-A03"}),
            "机构": (1, {"所在地区": "北京", "署名论文题名": "低资源场景下的检索增强生成",
                       "机构申请的专利申请号": "DEMO-A01"}),
        }
        self.assertEqual(set(examples), set(fields))
        for kind, (target, expected) in examples.items():
            self.assertEqual(set(expected), set(fields[kind]))
            for field, value in expected.items():
                with self.subTest(kind=kind, field=field):
                    form = dict(method="原始资料核对", basis="模拟资料第 2 页",
                                field2=field, detail=value)
                    _, summary = verify_evidence(self.cursor, kind, target, None, form)
                    self.assertIn(f"{field}：{value}", summary)

    def test_two_rephrasings_of_same_name(self):
        for a, b in [("姓名都是陈晨", "两边都叫陈晨"), ("中文名相同", "姓名拼写一致")]:
            with self.subTest(a=a):
                self.submit(value=a, other=b, error="缺失或与填写值不符")

    def test_untyped_legacy_form(self):
        self.submit(first="", second="", value="地址一致", other="更名记录一致", error="请选择两个不同")

    def test_invalid_evidence_categories(self):
        for key in ("", "姓名", "所在地区", "署名机构", "任意字段"):
            with self.subTest(key=key):
                self.submit(second=key, error="请选择两个不同")

    def test_duplicate_and_missing_values(self):
        for value in ("云岚研究院", "云岚 研究院。", "陈晨", "", "未详"):
            with self.subTest(value=value):
                self.submit(other=value, error="仅凭名称")

    def test_no_match_for_other_person_with_same_name(self):
        self.submit(target=4, error="缺失或与填写值不符")

    def test_second_fact_must_also_match(self):
        self.submit(other="多模态大模型的视觉对齐", error="发表论文题名」缺失")

    def test_person_and_previous_unmatched(self):
        row = self.submit()
        self.assertEqual(row["verify_basis"], "署名机构：云岚研究院；发表论文题名：低资源场景下的检索增强生成")

    def test_institution(self):
        self.submit(34, 1, "所在地区", "北京", "机构申请的专利申请号", "DEMO-A01")

    def test_paper(self):
        self.submit(36, 6, "发表日期", "2026-01-10", "作者署名", "刘可")

    def test_patent_roles_and_missing_publication(self):
        self.cursor.execute("UPDATE source_record SET object_type='专利', original_name=NULL WHERE source_locator=36")
        self.submit(36, 3, "申请日期", "2025-12-20", "公开日期", "2026-01-13", error="公开日期」缺失")
        self.submit(36, 3, "发明人", "陈晨", "个人申请人", "刘可", error="缺失")
        self.submit(36, 3, "发明人", "刘可", "个人申请人", "陈晨")

    def test_document_needs_matching_fact(self):
        self.submit(34, 1, "", "学校更名公告第2页", "所在地区", "姓名拼写一致", "原始资料核对", error="缺失")
        row = self.submit(34, 1, "", "学校更名公告第2页", "所在地区", "北京", "原始资料核对")
        self.assertEqual(row["verify_basis"], "资料出处：学校更名公告第2页；所在地区：北京")

    def test_storage_length_includes_labels(self):
        self.submit(34, 1, "", "档" * 499, "所在地区", "北京", "原始资料核对", error="500 字")

    def test_unmatched_stays_unlinked(self):
        row = self.submit(34, 0, "", "只有简称，缺少其他信息", "", "", "")
        self.assertEqual(row["match_state"], "已核验未匹配")

    def test_identifier(self):
        self.submit(34, 1, "", "DEMO-I02", "", "", "标识符比对", error="与目标实体一致")
        self.submit(34, 1, "", "DEMO-I01", "", "", "标识符比对")


if __name__ == "__main__":
    unittest.main()
