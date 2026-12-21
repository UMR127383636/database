"""分析汇总、联合录入和成果维护。"""

import hashlib
import json
import pymysql
from flask import abort, flash, redirect, render_template, request, url_for
from db import connect, read


def choices_for(c):
    return {
        "person": read(
            c,
            "SELECT researcher_id id,standard_name label,orcid code FROM researcher ORDER BY label,id",
        ),
        "org": read(
            c,
            "SELECT institution_id id,inst_name label,location code FROM institution ORDER BY label,id",
        ),
        "kw": read(
            c, "SELECT keyword_id id,std_keyword label FROM keyword ORDER BY label,id"
        ),
    }


def grouped(n, rows, scope=None):
    # Q4 的行已经按机构对、成果去重。Q5 按类别和编号区分同号论文、专利。
    groups = {}
    for row in rows:
        if n == 4:
            key = row["机构甲"], row["机构乙"]
            g = groups.setdefault(
                key, dict(a=key[0], b=key[1], papers=0, patents=0, rows=[])
            )
            g["papers" if row["合作类型"] == "共同发文" else "patents"] += 1
        else:
            key = row["类别"], row["编号"]
            g = groups.setdefault(
                key,
                dict(
                    kind=key[0],
                    wid=key[1],
                    title=row["成果名称"],
                    topics={},
                    sources={},
                    rows=[],
                ),
            )
            g["topics"][row["主题"]] = True
            if row["来源"] is not None:
                g["sources"].setdefault(row["来源"], set()).add(row["源记录"])
        g["rows"].append(row)
    if n == 4:
        return sorted(groups.values(), key=lambda g: -len(g["rows"]))

    def include(g):
        count = len(g["sources"])
        return {"multi": count > 1, "single": count == 1, "none": count == 0}.get(
            scope, True
        )

    return sorted(filter(include, groups.values()), key=lambda g: -len(g["sources"]))


def ids(values):
    if any(
        not v.isascii() or not v.isdecimal() or not 0 < int(v) <= 2147483647
        for v in values
    ):
        raise ValueError("请从列表选择有效的编号。")
    return list(dict.fromkeys(map(int, values)))


def insert_paper(c, f):
    title = f.get("title", "").strip()
    authors = ids(f.getlist("author"))
    if not title or not authors or not f.get("day"):
        raise ValueError("请填写题名、发表日期，并选择至少一位作者。")
    if len(authors) != len(f.getlist("author")):
        raise ValueError("同一作者只能列一次，多项署名机构可勾选在同一行。")
    c.execute(
        "INSERT INTO paper(paper_title,publish_date,doi,publish_medium,abstract) VALUES(%s,%s,%s,%s,%s)",
        (
            title,
            f["day"],
            *(f.get(k, "").strip() or None for k in ("doi", "medium", "abstract")),
        ),
    )
    pid = c.lastrowid
    for order, person in enumerate(authors, 1):
        signature = f.get(f"signature_{order}", "").strip()
        if not signature:
            raise ValueError("请按论文原文填写每位作者的署名。")
        c.execute(
            "INSERT INTO paper_writer VALUES(%s,%s,%s,%s)",
            (pid, person, order, signature),
        )
        for org in ids(f.getlist(f"org_{order}")):
            c.execute(
                "INSERT INTO paper_affiliation VALUES(%s,%s,%s)", (pid, person, org)
            )
    for topic in ids(f.getlist("topic")):
        c.execute("INSERT INTO paper_topic VALUES(%s,%s)", (pid, topic))
    for kw in ids(f.getlist("kw")):
        c.execute(
            "INSERT INTO paper_keyword(paper_id,keyword_id) VALUES(%s,%s)", (pid, kw)
        )
    source = f.get("source")
    inner = f.get("inner", "").strip()
    original = f.get("original", "").strip()
    locator = None
    if source or inner or original:
        if not source or not inner or not original:
            raise ValueError("关联来源时请同时填写来源、源内编号和原始题名。")
        c.execute(
            """INSERT INTO source_record(source_id,inner_record_id,object_type,original_name,verify_status)
                     VALUES(%s,%s,'论文',%s,'待核验')""",
            (ids([source])[0], inner, original),
        )
        locator = c.lastrowid
    return pid, locator


def revision(row):
    return hashlib.sha256(
        json.dumps(row, default=str, sort_keys=True).encode()
    ).hexdigest()


def register_workflows(app, meta):
    @app.route("/paper/new", methods=["GET", "POST"])
    def new_paper():
        with connect() as db, db.cursor() as c:
            if request.method == "POST":
                try:
                    pid, rid = insert_paper(c, request.form)
                    db.commit()
                except (ValueError, pymysql.MySQLError) as e:
                    db.rollback()
                    if isinstance(e, ValueError):
                        message = str(e)
                    else:
                        message = {
                            1062: "DOI 或同一来源的源内编号已存在。",
                            1452: "引用的基础资料不存在。",
                        }.get(e.args[0], "请核对字段长度、日期和编号。")
                    flash("整笔录入已回滚。" + message)
                else:
                    flash(
                        f"已保存论文 #{pid} 及关联信息。"
                        + (f"原始记录 #{rid} 等待核验。" if rid else "")
                    )
                    return redirect(url_for("detail", kind="论文", wid=pid, rid=rid))
            options = choices_for(c)
            options["topic"] = read(
                c, "SELECT topic_id id,topic_name label FROM topic ORDER BY label"
            )
            options["source"] = read(
                c,
                "SELECT source_id id,data_source_name label FROM data_source ORDER BY label",
            )
            return render_template("new.html", n=8, options=options, f=request.form)

    @app.route("/manage/<kind>/<int:wid>", methods=["GET", "POST"])
    def manage(kind, wid):
        table = {"论文": "paper", "专利": "patent"}.get(kind)
        if not table:
            abort(404)
        fields = meta[table][1][1:]
        with connect() as db, db.cursor() as c:
            post = request.method == "POST"
            rows = read(
                c,
                f"SELECT * FROM {table} WHERE {table}_id=%s"
                + (" FOR UPDATE" if post else ""),
                (wid,),
            )
            if not rows:
                abort(404)
            row = rows[0]
            version = revision(row)
            if post:
                f = request.form
                if version != f.get("version"):
                    db.rollback()
                    flash("这条成果已变更，请核对最新内容后重试。")
                    return redirect(request.path)
                try:
                    if f.get("action") == "delete":
                        if f.get("confirm") != f"{kind}{wid}":
                            raise ValueError("确认文字不一致，已取消删除。")
                        c.execute(f"DELETE FROM {table} WHERE {table}_id=%s", (wid,))
                        db.commit()
                        flash(f"已删除未被引用的{kind} #{wid}。")
                        return redirect(url_for("home"))
                    if f.get("action") != "save":
                        abort(400)
                    assignments = ", ".join(k + "=%s" for k, *_ in fields)
                    values = [f.get(k, "").strip() or None for k, *_ in fields]
                    c.execute(
                        f"UPDATE {table} SET {assignments} WHERE {table}_id=%s",
                        values + [wid],
                    )
                    db.commit()
                    flash("已更新基本信息，原始来源与关联关系保持不变。")
                    return redirect(url_for("detail", kind=kind, wid=wid))
                except (pymysql.MySQLError, ValueError) as e:
                    db.rollback()
                    flash(
                        str(e)
                        if isinstance(e, ValueError)
                        else {
                            1451: "已有署名、来源或其他关联，禁止删除。",
                            1062: "成果标识与已有记录重复。",
                            3819: "请检查空白字段或专利日期先后。",
                        }.get(e.args[0], "保存失败，请检查必填信息、日期和长度。")
                    )
            return render_template(
                "manage.html",
                n=8,
                fields=fields,
                kind=kind,
                wid=wid,
                row=row,
                version=version,
            )
