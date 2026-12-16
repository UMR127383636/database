USE tech6;
SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;
SET @topic=0,@src=0,@q='',@d1='',@d2='',@clock='申请';
SET SESSION group_concat_max_len = 1048576;
WITH selected AS (
 SELECT w.*,IF(w.kind='专利' AND @clock='公开',w.disclosed,w.dt) event_day
 FROM v_work w
 WHERE (@q='' OR LOCATE(@q,w.title)>0)
 AND (@topic=0 OR EXISTS (SELECT 1 FROM v_topic t WHERE t.kind=w.kind AND t.wid=w.wid AND t.topic_id=@topic))
 AND (@src=0 OR EXISTS (SELECT 1 FROM v_source s WHERE s.kind=w.kind AND s.wid=w.wid AND s.source_id=@src))
), works AS (
 SELECT * FROM selected WHERE (@d1='' OR event_day>=NULLIF(@d1,''))
 AND (@d2='' OR event_day<=NULLIF(@d2,''))
 AND (kind='论文' OR @clock='申请' OR event_day IS NOT NULL)
)
SELECT r.researcher_id 人员编号,r.standard_name 研究人员,COUNT(DISTINCT w.wid) 发文量,
GROUP_CONCAT(DISTINCT CONCAT(i.inst_name,' #',i.institution_id) ORDER BY i.inst_name SEPARATOR '、') 相关署名机构
FROM works w JOIN v_edges e USING(kind,wid)
JOIN researcher r USING(researcher_id) LEFT JOIN institution i USING(institution_id)
WHERE w.kind='论文' GROUP BY r.researcher_id,r.standard_name
ORDER BY 发文量 DESC,人员编号;
