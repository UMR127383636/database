"""数据库连接、初始化和六项查询。只依赖 PyMySQL。"""

import os, re
from pathlib import Path
from datetime import date
import pymysql
from pymysql.cursors import DictCursor

ROOT = Path(__file__).resolve().parent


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


def install(demo):
    with connect(True) as db, db.cursor() as c:
        c.execute("SHOW DATABASES LIKE 'tech6'")
        if c.fetchone():
            raise SystemExit("tech6 已存在，已停止初始化，未修改原库。")
        for name in ["01_schema.sql", "03_views.sql"] + (
            ["02_demo.sql"] if demo else []
        ):
            script = "\n".join(line for line in sql(name).splitlines() if not line.lstrip().startswith("--"))
            for stmt in script.split(";"):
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


