"""来源核验。字段、表名和关联路径只由服务端定义。"""

import re
import unicodedata


# 表、名称、标识符、标识符显示名
entities = {
    "论文": ("paper", "paper_title", "doi", "DOI"),
    "专利": ("patent", "patent_title", "patent_apply_id", "申请标识"),
    "机构": ("institution", "inst_name", "ror", "ROR"),
    "人员": ("researcher", "standard_name", "orcid", "ORCID"),
}

# 每种证据必须能回查所选目标。被核验对象自己的名称和别名不作为证据。
fields = {
    "论文": {
        "发表日期": "SELECT publish_date FROM paper WHERE paper_id=%s",
        "发表载体": "SELECT publish_medium FROM paper WHERE paper_id=%s",
        "作者署名": "SELECT signed_name FROM paper_writer WHERE paper_id=%s",
        "署名机构": """SELECT inst_name FROM paper_affiliation
                     JOIN institution USING(institution_id) WHERE paper_id=%s""",
    },
    "专利": {
        "申请日期": "SELECT apply_date FROM patent WHERE patent_id=%s",
        "公开日期": "SELECT public_date FROM patent WHERE patent_id=%s",
        "公开公告号": "SELECT public_notice_no FROM patent WHERE patent_id=%s",
        "发明人": """SELECT standard_name FROM patent_inventor
                   JOIN researcher USING(researcher_id) WHERE patent_id=%s""",
        "个人申请人": """SELECT standard_name FROM patent_applicant_person
                       JOIN researcher USING(researcher_id) WHERE patent_id=%s""",
        "机构申请人": """SELECT inst_name FROM patent_applicant_org
                       JOIN institution USING(institution_id) WHERE patent_id=%s""",
    },
    "人员": {
        "署名机构": """SELECT inst_name FROM paper_affiliation
                     JOIN institution USING(institution_id) WHERE researcher_id=%s""",
        "发表论文题名": """SELECT paper_title FROM paper_writer
                         JOIN paper USING(paper_id) WHERE researcher_id=%s""",
        "发明专利申请号": """SELECT patent_apply_id FROM patent_inventor
                           JOIN patent USING(patent_id) WHERE researcher_id=%s""",
        "个人申请的专利申请号": """SELECT patent_apply_id FROM patent_applicant_person
                           JOIN patent USING(patent_id) WHERE researcher_id=%s""",
    },
    "机构": {
        "所在地区": "SELECT location FROM institution WHERE institution_id=%s",
        "署名论文题名": """SELECT paper_title FROM paper_affiliation
                         JOIN paper USING(paper_id) WHERE institution_id=%s""",
        "机构申请的专利申请号": """SELECT patent_apply_id FROM patent_applicant_org
                           JOIN patent USING(patent_id) WHERE institution_id=%s""",
    },
}


def simplified(value):
    return re.sub(r"[\W_]+", "", unicodedata.normalize("NFKC", value or "")).casefold()


def verify_evidence(c, kind, target, original_name, form):
    """返回可存入原有两列的核验方式和依据。无效时抛出 ValueError。"""
    method = (form.get("method") or "").strip() or None
    basis = form.get("basis", "").strip()
    detail = form.get("detail", "").strip()
    first = form.get("field1", "")
    second = form.get("field2", "")
    if not basis or len(basis) > 500 or len(detail) > 500:
        raise ValueError("请填写核验依据或未匹配原因，每项限 500 字。")
    if not target:
        if method or first or second or detail:
            raise ValueError("保留未匹配时请只填写原因，不选择匹配方式。")
        return None, basis
    if method not in ("标识符比对", "多字段比对", "原始资料核对"):
        raise ValueError("请选择匹配方式。")

    table, name, code, code_label = entities[kind]
    c.execute(f"SELECT {name} AS label, {code} AS code FROM {table} WHERE {table}_id=%s FOR SHARE", (target,))
    row = c.fetchone()
    if not row:
        raise ValueError("所选实体不存在。")
    if method == "标识符比对":
        if first or second or detail:
            raise ValueError("标识符比对只需填写来源中的标识符。")
        if not row["code"] or basis.casefold() != row["code"].strip().casefold():
            raise ValueError(f"请填写与目标实体一致的{code_label}，缺少标识时请选择其他方式。")
        return method, basis

    values = {simplified(basis), simplified(detail)}
    invalid = {"", "未知", "未详", "不详", "无", "暂无", "未提供", "null", "na", "none",
               simplified(original_name), simplified(row["label"])}
    if len(values) != 2 or values & invalid or any(
        re.fullmatch(r"(仅|只)?(凭|因|有)?(同名|重名|名称|姓名|名字|题名|标题|机构名)(相同|一样|一致|匹配|合并)?", v)
        for v in values
    ):
        raise ValueError("两项证据须有实际内容且互不重复，仅凭名称不能匹配。")

    allowed = fields[kind]
    if method == "多字段比对":
        if first not in allowed or second not in allowed or first == second:
            raise ValueError("请选择两个不同且适用于该对象的核验字段。")
        checks = [(first, basis), (second, detail)]
        summary = f"{first}：{basis}；{second}：{detail}"
    else:
        if first or second not in allowed or len(simplified(basis)) < 3:
            raise ValueError("请注明具体的原始资料出处，并选择一项可核对的字段。")
        checks = [(second, detail)]
        summary = f"资料出处：{basis}；{second}：{detail}"
    if len(summary) > 500:
        raise ValueError("核验依据含字段名合计不能超过 500 字，请精简后重试。")

    for field, value in checks:
        c.execute(allowed[field] + " FOR SHARE", (target,))
        # 日期转为 ISO 字符串，保留编号中的标点和前导零。空值从不参与比对。
        candidates = (next(iter(record.values())) for record in c.fetchall())
        if not any(x is not None and str(x).strip().casefold() == value.casefold() for x in candidates):
            raise ValueError(f"所选对象的「{field}」缺失或与填写值不符。证据不足时请保留未匹配。")
    return method, summary
