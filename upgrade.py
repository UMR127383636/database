"""Upgrade existing tech6 in place. Stop writes and back up before --apply."""
import argparse
import getpass
import os
import re

from db import connect, missing_objects, read, run_section, sql

METHODS = ("标识符比对", "多字段比对", "原始资料核对")


def upgrade(apply):
    ddl = sql("01_schema.sql")
    column = re.search(r"(?m)^  (`verify_method` [^,]+),$", ddl)[1]
    constraint = re.search(r"(CONSTRAINT chk_source_evidence CHECK .*?\n  \)),", ddl, re.S)[1]
    with connect() as db, db.cursor() as c:
        has_column = bool(read(c, "SHOW COLUMNS FROM source_record LIKE 'verify_method'"))
        has_check = bool(read(c, """SELECT 1 FROM information_schema.table_constraints
            WHERE table_schema=DATABASE() AND table_name='source_record'
            AND constraint_name='chk_source_evidence' AND enforced='YES'"""))
        pending = read(c, """SELECT source_locator,object_type,original_name,verify_basis
            FROM source_record WHERE COALESCE(paper_id,patent_id,researcher_id,institution_id)
            IS NOT NULL""" + (" AND verify_method IS NULL" if has_column else "") +
            " ORDER BY source_locator")
        print("需人工确认核验方式的历史匹配记录数", len(pending))
        missing = missing_objects(c)
        print("需补建的对象", "、".join(missing) or "无")
        if not apply:
            print("只读检查。请先备份并暂停写入，再运行 python upgrade.py --apply。")
            return
        # Do not guess the method from an entity name or from free text.
        decisions = []
        if pending:
            print("请依据原始资料逐条确认。1 标识符比对，2 多字段比对，3 原始资料核对。")
            print("如证据不足，请按回车退出，先人工复核。")
        for row in pending:
            print(row["source_locator"], row["object_type"], row["original_name"], row["verify_basis"])
            choice = input("核验方式 [1/2/3] ").strip()
            if choice not in ("1", "2", "3"):
                raise SystemExit("已停止，本次未写入。")
            decisions.append((METHODS[int(choice)-1], row["source_locator"], row["verify_basis"]))
        if not has_column:
            c.execute("ALTER TABLE source_record ADD COLUMN " + column)
        for method, locator, basis in decisions:
            c.execute("""UPDATE source_record SET verify_method=%s
                WHERE source_locator=%s AND verify_basis=%s AND verify_method IS NULL""",
                      (method, locator, basis))
            if c.rowcount != 1:
                raise SystemExit("记录已变化，请复核并重新运行。")
        if not has_check:
            bad = read(c, "SELECT source_locator FROM source_record WHERE NOT " +
                       constraint.split(" CHECK ", 1)[1])
            if bad:
                raise SystemExit(f"核验依据不符合约束，请复核后重试。源记录编号 {bad}")
            c.execute("ALTER TABLE source_record ADD " + constraint)
        run_section(c, "03_views.sql")
        for name in missing:
            run_section(c, name)
        db.commit()
        print("升级完成。核验约束、视图、触发器及年度趋势存储过程已就绪，保留原有记录。")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--apply", action="store_true", help="确认已有备份且停止写入，执行升级")
    args = parser.parse_args()
    if "DB_PASSWORD" not in os.environ:
        os.environ["DB_PASSWORD"] = getpass.getpass("MySQL password: ")
    upgrade(args.apply)
