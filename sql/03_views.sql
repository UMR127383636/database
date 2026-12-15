USE tech6;
SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE OR REPLACE VIEW v_work AS
SELECT '论文' kind,paper_id wid,paper_title title,publish_date dt,NULL disclosed,doi code,publish_medium medium FROM paper
UNION ALL SELECT '专利',patent_id,patent_title,apply_date,public_date,patent_apply_id,public_notice_no FROM patent;
CREATE OR REPLACE VIEW v_topic AS
SELECT '论文' kind,paper_id wid,topic_id FROM paper_topic
UNION ALL SELECT '专利',patent_id,topic_id FROM patent_topic;
CREATE OR REPLACE VIEW v_source AS
SELECT object_type kind,COALESCE(paper_id,patent_id) wid,source_id,source_locator FROM source_record
WHERE paper_id IS NOT NULL OR patent_id IS NOT NULL;
CREATE OR REPLACE VIEW v_org AS
SELECT DISTINCT '论文' kind,paper_id wid,institution_id FROM paper_affiliation
UNION ALL SELECT '专利',patent_id,institution_id FROM patent_applicant_org;
CREATE OR REPLACE VIEW v_edges AS
SELECT '论文' kind,w.paper_id wid,'撰写' relation_name,w.researcher_id,a.institution_id,w.signed_name signature
FROM paper_writer w LEFT JOIN paper_affiliation a USING(paper_id,researcher_id)
UNION ALL SELECT '专利',patent_id,'发明',researcher_id,NULL,NULL FROM patent_inventor
UNION ALL SELECT '专利',patent_id,'个人申请',researcher_id,NULL,NULL FROM patent_applicant_person
UNION ALL SELECT '专利',patent_id,'机构申请',NULL,institution_id,NULL FROM patent_applicant_org;
CREATE OR REPLACE VIEW v_review AS
SELECT s.*,d.data_source_name,COALESCE(paper_id,patent_id,researcher_id,institution_id) target_id,
CASE WHEN verify_status='待核验' THEN '待核验'
WHEN COALESCE(paper_id,patent_id,researcher_id,institution_id) IS NULL THEN '已核验未匹配'
ELSE '已匹配' END match_state FROM source_record s JOIN data_source d USING(source_id);
