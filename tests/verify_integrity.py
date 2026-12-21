"""Additional DB-only acceptance tests. Run only on the original simulated tech6 dataset.
All test DML runs in a transaction and is rolled back. No DDL or deletes of databases.
"""
import getpass
import os
from pathlib import Path
import pymysql
from db import missing_objects, query_result

ROOT = Path(__file__).resolve().parent.parent
mode = "STRICT_TRANS_TABLES,NO_ZERO_DATE,NO_ZERO_IN_DATE,ONLY_FULL_GROUP_BY,NO_ENGINE_SUBSTITUTION"
password = os.environ.get("DB_PASSWORD")
if password is None:
    password = getpass.getpass("MySQL password: ")
db = pymysql.connect(host=os.getenv("DB_HOST", "127.0.0.1"),
                     port=int(os.getenv("DB_PORT", "3306")),
                     user=os.getenv("DB_USER", "root"), password=password,
                     database="tech6", charset="utf8mb4", collation="utf8mb4_unicode_ci",
                     autocommit=False,
                     init_command=f"SET SESSION sql_mode='{mode}', SESSION foreign_key_checks=1, SESSION unique_checks=1, SESSION group_concat_max_len=1048576")
count = 0

def ok(test, name):
    global count
    if not test:
        raise AssertionError(name)
    count += 1
    print(f"{count:02} PASS {name}")

with db, db.cursor() as c:
    def rows(stmt, args=None):
        c.execute(stmt, args)
        return c.fetchall()

    def scalar(stmt):
        return rows(stmt)[0][0]

    def reject(label, stmt, errors):
        try:
            c.execute(stmt)
        except pymysql.MySQLError as e:
            ok(e.args[0] in errors, f"{label} ({e.args[0]})")
        else:
            raise AssertionError(f"{label}: 非法写入未被拒绝")

    def execute_query(n, filters=None):
        c.execute("SET SESSION group_concat_max_len=1048576")
        c.execute("SET @topic=0,@src=0,@q='',@d1='',@d2='',@clock='申请'")
        if filters:
            c.execute(filters)
        return query_result(c, n)

    try:
        print("MySQL", scalar("SELECT VERSION()"))
        ok(rows("SELECT TABLE_TYPE,COUNT(*) FROM information_schema.tables WHERE table_schema='tech6' GROUP BY TABLE_TYPE") == (("BASE TABLE", 20), ("VIEW", 6)), "20 张基本表与 6 个视图")
        ok(not missing_objects(c), "来源核验触发器和年度趋势存储过程已安装")
        ok(tuple(scalar(f"SELECT COUNT(*) FROM {t}") for t in ("paper","patent","researcher","institution","data_source","source_record")) == (6,4,5,4,3,17), "初始化样例数量")
        ok(scalar("SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='tech6' AND table_type='BASE TABLE' AND engine='InnoDB'") == 20, "基本表全部采用事务引擎")
        ok(scalar("SELECT COUNT(DISTINCT table_name) FROM information_schema.table_constraints WHERE table_schema='tech6' AND constraint_type='PRIMARY KEY'") == 20, "每张基本表均有主键")
        ok(rows("SELECT @@foreign_key_checks,@@unique_checks")[0] == (1,1), "会话强制开启完整性检查")
        for n, expected in enumerate((10,4,5,5,39,13), 1):
            ok(len(execute_query(n)) == expected, f"Q{n} 初始样例结果 {expected} 行")
        ok(len(execute_query(1, "SET @topic=1,@src=2,@q='检索',@d1='2023-01-01',@d2='2023-12-31'")) == 1, "Q1 时间、主题、来源联合筛选")
        ok([int(r[2]) for r in execute_query(2, "SET @clock='公开'")] == [0,1,1,1], "Q2 公开年排除未知公开日")
        ok(sum(int(r[1]) for r in execute_query(2, "SET @topic=1")) == 3, "Q2 多源多主题按成果去重")
        ok(execute_query(2, "SET @topic=1,@src=2,@q='检索',@d1='2023-05-01',@d2='2023-05-01'")
           == ((2023,1,0),), "Q2 存储过程保留组合筛选及首尾日期")
        ok(execute_query(2, "SET @topic=1,@src=2,@q='跨模态',@clock='公开',@d1='2025-01-01'")
           == ((2025,0,1),), "Q2 存储过程按公开年统计跨源专利")
        ok(execute_query(2, "SET @q='不存在的样例题名'") == (), "Q2 空结果")
        ok(execute_query(3, "SET @topic=1")[0][2] == 3, "Q3 多机构署名不重复计数")
        ok(len(execute_query(4, "SET @topic=1")) == 4, "Q4 机构合作关系")
        ok({r[0] for r in execute_query(5, "SET @topic=1")} == {"检索增强生成"}, "Q5 只返回所选主题")
        ok(rows("SELECT source_locator,match_state FROM v_review WHERE target_id IS NULL ORDER BY source_locator") == ((34,"待核验"),(35,"已核验未匹配"),(36,"待核验")), "Q6 三态区别")
        c.execute("SAVEPOINT db_integrity")
        cross = [r for r in execute_query(6) if r[0].startswith("跨源收录")]
        ok({(r[0],r[1]) for r in cross} == {("跨源收录（论文）",1),("跨源收录（专利）",2)}
           and all("2 个来源" in r[4] and "实验室汇交" in r[4] for r in cross), "跨源收录按类型和规范编号汇总")
        c.execute("SAVEPOINT source_checks")
        c.execute("INSERT INTO source_record(source_id,inner_record_id,object_type,verify_status,paper_id,verify_method,verify_basis) VALUES(1,'P1-reprint','论文','已核验',1,'标识符比对','10.0000/demo.01')")
        ok(cross == [r for r in execute_query(6) if r[0].startswith("跨源收录")], "同源多条记录仅计一个来源")
        c.execute("DELETE FROM source_record WHERE paper_id=1 OR patent_id=1")
        ok(not any(r[1]==1 for r in execute_query(1)), "Q1 排除无来源的论文和专利")
        ok(execute_query(2)[0] == (2023,1,0), "Q2 排除无来源成果")
        ok(execute_query(3,"SET @topic=1")[0][2]==2, "Q3 不计未溯源论文")
        ok(not any(r[3]==1 for r in execute_query(4)), "Q4 不计未溯源合作")
        ok(not any(r[2]==1 for r in execute_query(5)), "Q5 不显示无来源成果")
        ok({r[4] for r in execute_query(6) if r[0]=="成果无来源" and r[1]==1}=={"论文","专利"}, "Q6 仍列出无来源成果")
        c.execute("ROLLBACK TO SAVEPOINT source_checks")
        # 直接执行 UPDATE，验证数据库本身能拒绝错误标识，且不改变原记录。
        for kind, col, code in [
            ("论文", "paper_id", "10.0000/demo.01"),
            ("专利", "patent_id", "DEMO-A01"),
            ("人员", "researcher_id", "DEMO-R01"),
            ("机构", "institution_id", "DEMO-I01"),
        ]:
            c.execute("INSERT INTO source_record(source_id,inner_record_id,object_type,verify_status) "
                      "VALUES(1,%s,%s,'待核验')", ("verify-test-" + kind, kind))
            locator = c.lastrowid
            change = (f"UPDATE source_record SET verify_status='已核验',verify_method='标识符比对',"
                      f"{col}=1,verify_basis=%s WHERE source_locator={locator}")
            reject(kind+" 标识符不符", c.mogrify(change, ("INVALID",)), (1644,))
            ok(scalar(f"SELECT match_state FROM v_review WHERE source_locator={locator}") == "待核验",
               kind+" 被拒绝后仍待核验")
            c.execute(change, (" " + code.lower() + " ",))
            ok(scalar(f"SELECT {col} FROM source_record WHERE source_locator={locator}") == 1,
               kind+" 标识符匹配")
            reject(kind+" 已关联后修改为错误依据", c.mogrify(change, ("INVALID",)), (1644,))
        reject("机构缺少 ROR", "UPDATE source_record SET institution_id=2,verify_status='已核验',"
               "verify_method='标识符比对',verify_basis='DEMO-I01' WHERE source_locator=34", (1644,))
        reject("更换专利后旧标识失效", "UPDATE source_record SET patent_id=1,verify_basis='DEMO-A02' "
               "WHERE source_locator=37", (1644,))
        c.execute("UPDATE source_record SET collect_batch='C1' WHERE source_locator=33")
        ok(scalar("SELECT collect_batch FROM source_record WHERE source_locator=33") == "C1",
           "修改采集批次无需重新核验历史依据")
        c.execute("ROLLBACK TO SAVEPOINT source_checks")
        case_list = [
            ("缺少核验方式","UPDATE source_record SET verify_status='已核验',institution_id=1,verify_basis='仅名称相同' WHERE source_locator=34",(3819,)),
            ("同名不能作为匹配方式","UPDATE source_record SET verify_method='同名' WHERE source_locator=33",(3819,)),
            ("仅同名说明","UPDATE source_record SET verify_basis='仅名称相同' WHERE source_locator=33",(3819,)),
            ("空匹配方式","UPDATE source_record SET verify_method=NULL WHERE source_locator=33",(3819,)),
            ("待核验不可填匹配方式","UPDATE source_record SET verify_method='多字段比对' WHERE source_locator=34",(3819,)),
            ("重复自然标识 DOI","UPDATE paper SET doi='10.0000/demo.01' WHERE paper_id=2",(1062,)),
            ("重复自然标识 ORCID","UPDATE researcher SET orcid='DEMO-R01' WHERE researcher_id=2",(1062,)),
            ("重复自然标识 ROR","UPDATE institution SET ror='DEMO-I01' WHERE institution_id=2",(1062,)),
            ("重复来源名称","UPDATE data_source SET data_source_name='学术文献库' WHERE source_id=2",(1062,)),
            ("重复申请标识","UPDATE patent SET patent_apply_id='DEMO-A01' WHERE patent_id=2",(1062,)),
            ("重复公告号","UPDATE patent SET public_notice_no='DEMO-N01' WHERE patent_id=3",(1062,)),
            ("重复来源内编号","UPDATE source_record SET inner_record_id='P1' WHERE source_locator=31",(1062,)),
            ("必填论文发表日期","UPDATE paper SET publish_date=NULL WHERE paper_id=1",(1048,)),
            ("非法日期","UPDATE paper SET publish_date='2025-02-30' WHERE paper_id=1",(1292,)),
            ("零日期","UPDATE patent SET apply_date='0000-00-00' WHERE patent_id=1",(1292,)),
            ("公开早于申请","UPDATE patent SET public_date='2022-01-01' WHERE patent_id=1",(3819,)),
            ("空白标题","UPDATE paper SET paper_title='  ' WHERE paper_id=1",(3819,)),
            ("空白唯一标识","UPDATE paper SET doi='  ' WHERE paper_id=1",(3819,)),
            ("类型不合法","UPDATE source_record SET object_type='其他' WHERE source_locator=34",(1265,)),
            ("核验状态不合法","UPDATE source_record SET verify_status='通过' WHERE source_locator=34",(1265,)),
            ("多目标","UPDATE source_record SET paper_id=1 WHERE source_locator=33",(3819,)),
            ("目标类型不一致","UPDATE source_record SET institution_id=NULL,paper_id=1 WHERE source_locator=33",(3819,)),
            ("待核验提前匹配","UPDATE source_record SET institution_id=1 WHERE source_locator=34",(3819,)),
            ("已核验未说明依据","UPDATE source_record SET verify_status='已核验' WHERE source_locator=34",(3819,)),
            ("已核验空白依据","UPDATE source_record SET verify_basis='  ' WHERE source_locator=33",(3819,)),
            ("无效来源外键","UPDATE source_record SET source_id=999999 WHERE source_locator=31",(1452,)),
            ("无效论文目标外键","UPDATE source_record SET paper_id=999999 WHERE source_locator=30",(1452,)),
            ("无效专利目标外键","UPDATE source_record SET patent_id=999999 WHERE source_locator=37",(1452,)),
            ("无效人员目标外键","UPDATE source_record SET researcher_id=999999 WHERE source_locator=32",(1452,)),
            ("无效机构目标外键","UPDATE source_record SET institution_id=999999 WHERE source_locator=33",(1452,)),
            ("非作者的机构署名","INSERT INTO paper_affiliation VALUES(1,5,1)",(1452,)),
            ("非作者的原始署名","INSERT INTO paper_raw_affiliation VALUES(1,5,'测试')",(1452,)),
            ("重复作者位次","INSERT INTO paper_writer VALUES(1,5,1,'刘可')",(1062,)),
            ("非正作者位次","INSERT INTO paper_writer VALUES(1,5,0,'刘可')",(3819,)),
            ("重复论文主题","INSERT INTO paper_topic VALUES(1,1)",(1062,)),
            ("无效主题引用","INSERT INTO patent_topic VALUES(1,999999)",(1452,)),
            ("负数词频","INSERT INTO paper_keyword VALUES(1,3,-1)",(3819,)),
            ("孤立个人申请人","INSERT INTO patent_applicant_person VALUES(1,999999)",(1452,)),
            ("孤立机构申请人","INSERT INTO patent_applicant_org VALUES(1,999999)",(1452,)),
            ("删除被引用论文","DELETE FROM paper WHERE paper_id=1",(1451,)),
            ("删除被引用来源","DELETE FROM data_source WHERE source_id=1",(1451,)),
        ]
        for label, stmt, errors in case_list:
            reject(label, stmt, errors)
        c.execute("UPDATE paper SET doi='corrected-doi' WHERE paper_id=1")
        c.execute("UPDATE researcher SET orcid='corrected-orcid' WHERE researcher_id=1")
        c.execute("UPDATE institution SET ror='corrected-ror' WHERE institution_id=1")
        c.execute("UPDATE data_source SET data_source_name='更正后的来源' WHERE source_id=1")
        ok(scalar("SELECT COUNT(*) FROM paper_writer WHERE paper_id=1") == 2, "更正 DOI 不破坏作者联系")
        ok(scalar("SELECT COUNT(*) FROM researcher_alias WHERE researcher_id=1") == 2, "更正 ORCID 不破坏别名联系")
        ok(scalar("SELECT COUNT(*) FROM institution_alias WHERE institution_id=1") == 2, "更正 ROR 不破坏别名联系")
        ok(scalar("SELECT COUNT(*) FROM v_review WHERE source_id=1 AND data_source_name='更正后的来源'") == 7, "更正来源名称不破坏来源追溯")
        ok(scalar("SELECT COUNT(*) FROM paper WHERE doi IS NULL") >= 2, "多个未知 DOI 合法")
        ok(scalar("SELECT COUNT(*) FROM researcher WHERE standard_name='陈晨'") == 2, "同名人员独立保留")
        c.execute("UPDATE source_record SET verify_status='已核验',verify_basis='测试：暂未匹配' WHERE source_locator=34")
        ok(scalar("SELECT match_state FROM v_review WHERE source_locator=34") == "已核验未匹配", "核验后暂未匹配合法")
        c.execute("UPDATE source_record SET institution_id=1,verify_method='原始资料核对',verify_basis='核对学校更名文件及地址' WHERE source_locator=34")
        ok(scalar("SELECT match_state FROM v_review WHERE source_locator=34") == "已匹配", "补充依据后关联合法")
        # Produce more than MySQL's usual 1024-byte GROUP_CONCAT default to test real truncation.
        for i in range(20):
            c.execute("INSERT INTO topic(topic_name) VALUES(%s)", (f"测试{i:02}"+"长"*75,))
            c.execute("INSERT INTO paper_topic VALUES(1,%s)", (c.lastrowid,))
        long_row = next(r for r in execute_query(1, "SET @q='低资源'") if r[1] == 1)
        ok(len(long_row[7].encode("utf8")) > 1024 and "测试19" in long_row[7], "长主题列表不被默认 1024 字节截断")
        c.execute("ROLLBACK TO SAVEPOINT db_integrity")
        ok(scalar("SELECT COUNT(*) FROM topic") == 3 and scalar("SELECT match_state FROM v_review WHERE source_locator=34") == "待核验", "回滚后恢复原始数据")
    finally:
        db.rollback()

print("通过", count, "项数据库专项测试（写入全部回滚）")
