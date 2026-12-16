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
SELECT t.topic_name 主题,w.kind 类别,w.wid 编号,w.title 成果名称,e.relation_name 关系,
CONCAT(r.standard_name,' #',r.researcher_id) 人员,e.signature 原署名,
CONCAT(i.inst_name,' #',i.institution_id) 机构,d.data_source_name 来源,s.source_locator 源记录
FROM works w JOIN v_topic x USING(kind,wid) JOIN topic t USING(topic_id)
LEFT JOIN v_edges e USING(kind,wid) LEFT JOIN researcher r USING(researcher_id)
LEFT JOIN institution i USING(institution_id) LEFT JOIN v_source s USING(kind,wid)
LEFT JOIN data_source d USING(source_id)
WHERE (@topic=0 OR x.topic_id=@topic)
ORDER BY 主题,类别,编号,关系,人员,机构,源记录;
