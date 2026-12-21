"""数据库连接、初始化和六项查询。只依赖 PyMySQL。"""

import os, re
from pathlib import Path
from datetime import date
import pymysql
from pymysql.cursors import DictCursor

ROOT = Path(__file__).resolve().parent
MAX_INT = 2147483647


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


# database.sql 是建表、视图和查询的唯一正式定义。
def sql(name):
    if name == "02_demo.sql":
        return (ROOT / "tests" / "demo_data.sql").read_text(encoding="utf8")
    chunks = re.split(
        r"(?m)^-- @section ([A-Za-z0-9_.]+)[ \t]*$",
        (ROOT / "database.sql").read_text(encoding="utf8")
    )
    sections = dict(zip(chunks[1::2], chunks[2::2]))
    return sections[name].strip()


def missing_objects(c):
    """检查旧库及中断的升级，只补建尚不存在的数据库对象。"""
    missing = []
    c.execute("""SELECT 1 FROM information_schema.triggers
        WHERE trigger_schema=DATABASE() AND trigger_name='trg_verify_identifier'
        AND event_object_table='source_record' AND event_manipulation='UPDATE'
        AND action_timing='AFTER'""")
    if not c.fetchone():
        missing.append("04_trigger.sql")
    c.execute("""SELECT 1 FROM information_schema.routines
        WHERE routine_schema=DATABASE() AND routine_type='PROCEDURE'
        AND routine_name='get_topic_trend'""")
    if not c.fetchone():
        missing.append("05_trend.sql")
    return missing


def run_section(c, name):
    script = "\n".join(line for line in sql(name).splitlines()
                       if not line.lstrip().startswith("--"))
    # DELIMITER 是 Workbench 客户端指令。向 MySQL 发送整个触发器定义。
    if script.startswith("DELIMITER $$"):
        definition, end = script.removeprefix("DELIMITER $$").split("$$")
        if end.strip() != "DELIMITER ;":
            raise ValueError(f"{name} 结束分隔符错误")
        c.execute(definition.strip())
        return
    for stmt in script.split(";"):
        if stmt.strip():
            c.execute(stmt)


def install(demo):
    with connect(True) as db, db.cursor() as c:
        c.execute("SHOW DATABASES LIKE 'tech6'")
        if c.fetchone():
            raise SystemExit("tech6 已存在，已停止初始化，未修改原库。")
        for name in ["01_schema.sql", "03_views.sql", "04_trigger.sql", "05_trend.sql"]:
            run_section(c, name)
        if demo:
            run_section(c, "02_demo.sql")
        db.commit()
        print("tech6 初始化完成")


def query_result(c, n):
    # 不执行示例 SET 语句，以免覆盖网页传入的参数。
    statement = sql(f"Q{n}.sql")
    start = "CALL " if n == 2 else "WITH "
    c.execute(statement[statement.index(start):])
    rows = c.fetchall()
    # CALL 最后还会返回一个状态结果集。
    while c.nextset():
        pass
    return rows


def valid_date(value):
    try:
        parsed = date.fromisoformat(value)
    except ValueError:
        return False
    return parsed.year >= 1000 and parsed.isoformat() == value


def query(c, n, a):
    d1, d2 = a.get("d1", ""), a.get("d2", "")
    for d in (d1, d2):
        if d and not valid_date(d):
            raise ValueError("日期格式错误")
    if d1 and d2 and d1 > d2:
        raise ValueError("起始日不能晚于结束日")
    topic = int(a.get("topic") or 0)
    source = int(a.get("src") or 0)
    if not (0 <= topic <= MAX_INT and 0 <= source <= MAX_INT):
        raise ValueError("主题或来源编号超出范围")
    c.execute(
        "SET @q=%s,@topic=%s,@src=%s,@d1=%s,@d2=%s,@clock=%s",
        (
            a.get("q", "").strip(),
            topic,
            source,
            d1,
            d2,
            "公开" if a.get("clock") == "公开" else "申请",
        ),
    )
    if n == 1:
        filters = [int(a.get(key) or 0) for key in ("person", "org", "kw")]
        if any(value < 0 or value > MAX_INT for value in filters):
            raise ValueError("人员、机构或关键词编号超出范围")
        c.execute(
            "SET @kind=%s,@code=%s,@person=%s,@org=%s,@kw=%s",
            (
                a.get("kind", ""),
                a.get("code", "").strip(),
                *filters,
            ),
        )
    return query_result(c, n)


def read(c, s, args=None):
    c.execute(s, args)
    return c.fetchall()


