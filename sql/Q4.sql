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
SELECT CONCAT(i.inst_name,' #',i.institution_id) 机构甲,CONCAT(j.inst_name,' #',j.institution_id) 机构乙,
IF(w.kind='论文','共同发文','共同申请') 合作类型,w.wid 成果编号,w.title 相关成果,w.event_day 统计日期
FROM works w JOIN v_org a USING(kind,wid)
JOIN v_org b ON a.kind=b.kind AND a.wid=b.wid AND a.institution_id<b.institution_id
JOIN institution i ON a.institution_id=i.institution_id JOIN institution j ON b.institution_id=j.institution_id
ORDER BY 机构甲,机构乙,统计日期;
