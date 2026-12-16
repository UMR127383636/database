USE tech6;
SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;
SET @topic=0,@src=0,@q='',@d1='',@d2='',@clock='申请';
SET SESSION group_concat_max_len = 1048576;
WITH nameset AS (
 SELECT institution_id,inst_name nm FROM institution
 UNION SELECT institution_id,alias_name FROM institution_alias
)
SELECT '疑似重复论文' 问题,a.paper_id 编号,a.paper_title 对象,b.paper_id 对照编号,'同题名，需核对作者、时间及 DOI' 说明
FROM paper a JOIN paper b ON REPLACE(TRIM(a.paper_title),' ','')=REPLACE(TRIM(b.paper_title),' ','') AND a.paper_id<b.paper_id
UNION ALL SELECT '疑似重复机构',a.institution_id,GROUP_CONCAT(DISTINCT a.nm ORDER BY a.nm SEPARATOR '、'),b.institution_id,'机构名或别名重合'
FROM nameset a JOIN nameset b ON a.nm=b.nm AND a.institution_id<b.institution_id
GROUP BY a.institution_id,b.institution_id
UNION ALL SELECT '论文缺少字段',paper_id,paper_title,NULL,CONCAT_WS('、',IF(doi IS NULL,'DOI',NULL),IF(publish_medium IS NULL,'载体',NULL),IF(NOT EXISTS(SELECT 1 FROM paper_writer w WHERE w.paper_id=p.paper_id),'作者',NULL),IF(NOT EXISTS(SELECT 1 FROM paper_topic t WHERE t.paper_id=p.paper_id),'主题',NULL),IF(NOT EXISTS(SELECT 1 FROM paper_keyword k WHERE k.paper_id=p.paper_id),'关键词',NULL)) AS 说明
FROM paper p HAVING 说明<>''
UNION ALL SELECT '专利缺少字段',patent_id,patent_title,NULL,CONCAT_WS('、',IF(public_date IS NULL,'公开日未知或未公开',NULL),IF(public_notice_no IS NULL,'公告号',NULL),IF(NOT EXISTS(SELECT 1 FROM patent_inventor v WHERE v.patent_id=p.patent_id),'发明人',NULL),IF(NOT EXISTS(SELECT 1 FROM patent_applicant_person v WHERE v.patent_id=p.patent_id) AND NOT EXISTS(SELECT 1 FROM patent_applicant_org v WHERE v.patent_id=p.patent_id),'申请人',NULL),IF(NOT EXISTS(SELECT 1 FROM patent_topic v WHERE v.patent_id=p.patent_id),'主题',NULL),IF(NOT EXISTS(SELECT 1 FROM patent_keyword k WHERE k.patent_id=p.patent_id),'关键词',NULL)) AS 说明
FROM patent p HAVING 说明<>''
UNION ALL SELECT '缺少署名机构',paper_id,signed_name,researcher_id,IF(EXISTS(SELECT 1 FROM paper_raw_affiliation r WHERE r.paper_id=w.paper_id AND r.researcher_id=w.researcher_id),'仅保留原始机构名','未提供署名机构')
FROM paper_writer w WHERE NOT EXISTS(SELECT 1 FROM paper_affiliation a WHERE a.paper_id=w.paper_id AND a.researcher_id=w.researcher_id)
UNION ALL SELECT '成果无来源',wid,title,NULL,kind FROM v_work w WHERE NOT EXISTS(SELECT 1 FROM v_source s WHERE s.kind=w.kind AND s.wid=w.wid)
UNION ALL SELECT match_state,source_locator,original_name,NULL,CONCAT_WS(' · ',object_type,data_source_name,verify_basis)
FROM v_review WHERE target_id IS NULL
ORDER BY 问题,编号,对照编号,对象;
