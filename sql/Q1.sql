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
SELECT kind 类别,wid 编号,title 成果名称,dt 发表或申请日,disclosed 公开日,code DOI或申请号,medium 载体或公告号,
(SELECT GROUP_CONCAT(topic_name ORDER BY topic_id SEPARATOR '、') FROM v_topic t JOIN topic USING(topic_id) WHERE t.kind=w.kind AND t.wid=w.wid) 技术主题,
(SELECT GROUP_CONCAT(DISTINCT data_source_name ORDER BY data_source_name SEPARATOR '、') FROM v_source s JOIN data_source USING(source_id) WHERE s.kind=w.kind AND s.wid=w.wid) 数据来源
FROM works w ORDER BY event_day DESC,kind,wid;
