USE tech6;
SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;
SET SESSION sql_mode = 'STRICT_TRANS_TABLES,NO_ZERO_DATE,NO_ZERO_IN_DATE,ONLY_FULL_GROUP_BY,NO_ENGINE_SUBSTITUTION';
SET SESSION foreign_key_checks = 1;
SET SESSION unique_checks = 1;
SET SESSION group_concat_max_len = 1048576;
-- 页面总览与核验队列
SELECT (SELECT COUNT(*) FROM paper) 论文,(SELECT COUNT(*) FROM patent) 专利,
 (SELECT COUNT(*) FROM researcher) 人员,(SELECT COUNT(*) FROM institution) 机构,
 (SELECT COUNT(*) FROM source_record WHERE verify_status='待核验') 待核验;
SELECT * FROM v_review ORDER BY target_id IS NULL DESC,source_locator DESC;
SELECT * FROM data_source ORDER BY source_id;
SELECT * FROM topic ORDER BY topic_id;
-- 论文及专利详情示例
SET @kind='论文', @id=1;
SELECT * FROM paper WHERE @kind='论文' AND paper_id=@id;
SELECT * FROM patent WHERE @kind='专利' AND patent_id=@id;
SELECT * FROM paper_raw_affiliation WHERE @kind='论文' AND paper_id=@id;
SELECT * FROM paper_keyword JOIN keyword USING(keyword_id) WHERE @kind='论文' AND paper_id=@id;
SELECT * FROM patent_keyword JOIN keyword USING(keyword_id) WHERE @kind='专利' AND patent_id=@id;
SELECT * FROM v_review WHERE object_type=@kind AND target_id=@id;
SELECT * FROM v_topic JOIN topic USING(topic_id) WHERE kind=@kind AND wid=@id;
SELECT e.*,standard_name,inst_name,author_order FROM v_edges e
 LEFT JOIN researcher USING(researcher_id) LEFT JOIN institution USING(institution_id)
 LEFT JOIN paper_writer w ON e.kind='论文' AND w.paper_id=e.wid AND w.researcher_id=e.researcher_id
 WHERE kind=@kind AND wid=@id ORDER BY kind,author_order;
-- 演示核验，末尾回滚
START TRANSACTION;
SELECT * FROM source_record WHERE source_locator=36 AND verify_status='待核验' FOR UPDATE;
UPDATE source_record SET paper_id=6,verify_status='已核验',verify_basis='题名与作者经人工核对（示例）'
 WHERE source_locator=36 AND object_type='论文' AND verify_status='待核验';
SELECT * FROM v_review WHERE source_locator=36;
ROLLBACK;
