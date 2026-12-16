-- 第六组：面向科技情报分析的多源数据融合与知识关联数据库系统设计
-- 分析领域：生成式人工智能
-- MySQL 8.0.16+；在独立的空环境中执行，tech6 不应已存在。
-- 本文件只包含基本表、完整性约束及 Q1 至 Q6 查询。
-- 不插入测试数据、不创建持久视图；WITH 表达式只在当前查询中有效。
-- 首次运行 Q1 至 Q6 将返回空结果。录入真实数据后，仅执行需要的查询段。
-- 不要在已有 tech6 中重复执行建库建表部分。

-- ============================================================
-- 一、数据库与20张基本表
-- ============================================================
SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;
SET SESSION sql_mode = 'STRICT_TRANS_TABLES,NO_ZERO_DATE,NO_ZERO_IN_DATE,ONLY_FULL_GROUP_BY,NO_ENGINE_SUBSTITUTION';
SET SESSION foreign_key_checks = 1;
SET SESSION unique_checks = 1;

CREATE DATABASE tech6 CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

USE tech6;

CREATE TABLE data_source (
  `source_id` INT NOT NULL AUTO_INCREMENT COMMENT '数据源ID',
  `data_source_name` VARCHAR(100) NOT NULL COMMENT '数据源名称',
  CHECK (CHAR_LENGTH(TRIM(data_source_name)) > 0),
  `source_type` VARCHAR(60) NOT NULL COMMENT '来源类型',
  CHECK (CHAR_LENGTH(TRIM(source_type)) > 0),
  `coverage_scope` VARCHAR(255) NULL COMMENT '统计覆盖范围',
  CHECK (CHAR_LENGTH(TRIM(coverage_scope)) > 0),
  `coverage_year` VARCHAR(60) NULL COMMENT '覆盖年份',
  CHECK (CHAR_LENGTH(TRIM(coverage_year)) > 0),
  `coverage_doc_type` VARCHAR(100) NULL COMMENT '覆盖文献类型',
  CHECK (CHAR_LENGTH(TRIM(coverage_doc_type)) > 0),
  `coverage_region` VARCHAR(100) NULL COMMENT '覆盖国家或地区',
  CHECK (CHAR_LENGTH(TRIM(coverage_region)) > 0),
  PRIMARY KEY (source_id),
  UNIQUE (data_source_name)
) ENGINE=InnoDB COMMENT='数据源';

CREATE TABLE paper (
  `paper_id` INT NOT NULL AUTO_INCREMENT COMMENT '论文ID',
  `doi` VARCHAR(150) NULL COMMENT 'DOI',
  CHECK (CHAR_LENGTH(TRIM(doi)) > 0),
  `paper_title` VARCHAR(500) NOT NULL COMMENT '论文标题',
  CHECK (CHAR_LENGTH(TRIM(paper_title)) > 0),
  `publish_date` DATE NOT NULL COMMENT '发表日期',
  `abstract` TEXT NULL COMMENT '摘要',
  `publish_medium` VARCHAR(255) NULL COMMENT '发表载体',
  CHECK (CHAR_LENGTH(TRIM(publish_medium)) > 0),
  PRIMARY KEY (paper_id),
  UNIQUE (doi)
) ENGINE=InnoDB COMMENT='论文';

CREATE TABLE patent (
  `patent_id` INT NOT NULL AUTO_INCREMENT COMMENT '专利ID',
  `patent_apply_id` VARCHAR(100) NOT NULL COMMENT '标准申请标识',
  CHECK (CHAR_LENGTH(TRIM(patent_apply_id)) > 0),
  `patent_title` VARCHAR(500) NOT NULL COMMENT '专利名称',
  CHECK (CHAR_LENGTH(TRIM(patent_title)) > 0),
  `apply_date` DATE NOT NULL COMMENT '申请日期',
  `public_date` DATE NULL COMMENT '公开日期',
  `public_notice_no` VARCHAR(100) NULL COMMENT '公开公告号',
  CHECK (CHAR_LENGTH(TRIM(public_notice_no)) > 0),
  `abstract` TEXT NULL COMMENT '摘要',
  PRIMARY KEY (patent_id),
  UNIQUE (patent_apply_id),
  UNIQUE (public_notice_no),
  CHECK (public_date IS NULL OR public_date >= apply_date)
) ENGINE=InnoDB COMMENT='专利';

CREATE TABLE researcher (
  `researcher_id` INT NOT NULL AUTO_INCREMENT COMMENT '人员ID',
  `standard_name` VARCHAR(100) NOT NULL COMMENT '标准姓名',
  CHECK (CHAR_LENGTH(TRIM(standard_name)) > 0),
  `orcid` VARCHAR(50) NULL COMMENT 'ORCID',
  CHECK (CHAR_LENGTH(TRIM(orcid)) > 0),
  PRIMARY KEY (researcher_id),
  UNIQUE (orcid)
) ENGINE=InnoDB COMMENT='研究人员';

CREATE TABLE institution (
  `institution_id` INT NOT NULL AUTO_INCREMENT COMMENT '机构ID',
  `inst_name` VARCHAR(255) NOT NULL COMMENT '机构名称',
  CHECK (CHAR_LENGTH(TRIM(inst_name)) > 0),
  `location` VARCHAR(100) NULL COMMENT '所在地区',
  CHECK (CHAR_LENGTH(TRIM(location)) > 0),
  `ror` VARCHAR(50) NULL COMMENT 'ROR',
  CHECK (CHAR_LENGTH(TRIM(ror)) > 0),
  PRIMARY KEY (institution_id),
  UNIQUE (ror)
) ENGINE=InnoDB COMMENT='机构';

CREATE TABLE topic (
  `topic_id` INT NOT NULL AUTO_INCREMENT COMMENT '主题ID',
  `topic_name` VARCHAR(100) NOT NULL COMMENT '规范主题名',
  CHECK (CHAR_LENGTH(TRIM(topic_name)) > 0),
  `topic_desc` TEXT NULL COMMENT '主题描述',
  PRIMARY KEY (topic_id),
  UNIQUE (topic_name)
) ENGINE=InnoDB COMMENT='技术主题';

CREATE TABLE keyword (
  `keyword_id` INT NOT NULL AUTO_INCREMENT COMMENT '关键词ID',
  `std_keyword` VARCHAR(100) NOT NULL COMMENT '规范关键词',
  CHECK (CHAR_LENGTH(TRIM(std_keyword)) > 0),
  `keyword_desc` TEXT NULL COMMENT '关键词说明',
  PRIMARY KEY (keyword_id),
  UNIQUE (std_keyword)
) ENGINE=InnoDB COMMENT='关键词';

CREATE TABLE source_record (
  `source_locator` INT NOT NULL AUTO_INCREMENT COMMENT '源记录定位符',
  `source_id` INT NOT NULL COMMENT '数据源ID',
  `inner_record_id` VARCHAR(120) NOT NULL COMMENT '来源内记录标识',
  CHECK (CHAR_LENGTH(TRIM(inner_record_id)) > 0),
  `source_url` VARCHAR(2048) NULL COMMENT '来源网址',
  CHECK (CHAR_LENGTH(TRIM(source_url)) > 0),
  `object_type` ENUM('论文','专利','人员','机构') NOT NULL COMMENT '对象类型',
  `original_name` VARCHAR(500) NULL COMMENT '原始名称',
  CHECK (CHAR_LENGTH(TRIM(original_name)) > 0),
  `original_content` TEXT NULL COMMENT '原始内容',
  `collect_batch` VARCHAR(80) NULL COMMENT '采集批次',
  CHECK (CHAR_LENGTH(TRIM(collect_batch)) > 0),
  `verify_status` ENUM('待核验','已核验') NOT NULL COMMENT '核验状态',
  `paper_id` INT NULL COMMENT '对应论文',
  `patent_id` INT NULL COMMENT '对应专利',
  `researcher_id` INT NULL COMMENT '对应人员',
  `institution_id` INT NULL COMMENT '对应机构',
  `verify_basis` VARCHAR(500) NULL COMMENT '核查依据或未匹配原因',
  CHECK (CHAR_LENGTH(TRIM(verify_basis)) > 0),
  PRIMARY KEY (source_locator),
  UNIQUE (source_id,inner_record_id),
  CHECK ((paper_id IS NOT NULL) + (patent_id IS NOT NULL) + (researcher_id IS NOT NULL) + (institution_id IS NOT NULL) <= 1),
  CHECK (verify_status='已核验' OR ((paper_id IS NOT NULL) + (patent_id IS NOT NULL) + (researcher_id IS NOT NULL) + (institution_id IS NOT NULL))=0),
  CHECK (verify_status='待核验' OR COALESCE(CHAR_LENGTH(TRIM(verify_basis)),0)>0),
  CHECK (verify_status IN ('待核验','已核验')),
  CHECK (object_type IN ('论文','专利','人员','机构')),
  CHECK (paper_id IS NULL OR object_type='论文'),
  CHECK (patent_id IS NULL OR object_type='专利'),
  CHECK (researcher_id IS NULL OR object_type='人员'),
  CHECK (institution_id IS NULL OR object_type='机构'),
  FOREIGN KEY (source_id) REFERENCES data_source (source_id),
  FOREIGN KEY (paper_id) REFERENCES paper (paper_id),
  FOREIGN KEY (patent_id) REFERENCES patent (patent_id),
  FOREIGN KEY (researcher_id) REFERENCES researcher (researcher_id),
  FOREIGN KEY (institution_id) REFERENCES institution (institution_id)
) ENGINE=InnoDB COMMENT='源记录';

CREATE TABLE researcher_alias (
  `researcher_id` INT NOT NULL COMMENT '研究人员ID',
  `alias_name` VARCHAR(255) NOT NULL COMMENT '人员别名',
  CHECK (CHAR_LENGTH(TRIM(alias_name)) > 0),
  PRIMARY KEY (researcher_id,alias_name),
  FOREIGN KEY (researcher_id) REFERENCES researcher (researcher_id)
) ENGINE=InnoDB COMMENT='人员别名';

CREATE TABLE institution_alias (
  `institution_id` INT NOT NULL COMMENT '机构ID',
  `alias_name` VARCHAR(255) NOT NULL COMMENT '机构简称或曾用名',
  CHECK (CHAR_LENGTH(TRIM(alias_name)) > 0),
  PRIMARY KEY (institution_id,alias_name),
  FOREIGN KEY (institution_id) REFERENCES institution (institution_id)
) ENGINE=InnoDB COMMENT='机构简称或曾用名';

CREATE TABLE paper_writer (
  `paper_id` INT NOT NULL COMMENT '论文ID',
  `researcher_id` INT NOT NULL COMMENT '研究人员ID',
  `author_order` INT NOT NULL COMMENT '作者位次',
  `signed_name` VARCHAR(100) NOT NULL COMMENT '署名姓名',
  CHECK (CHAR_LENGTH(TRIM(signed_name)) > 0),
  PRIMARY KEY (paper_id,researcher_id),
  UNIQUE (paper_id,author_order),
  CHECK (author_order>0),
  FOREIGN KEY (paper_id) REFERENCES paper (paper_id),
  FOREIGN KEY (researcher_id) REFERENCES researcher (researcher_id)
) ENGINE=InnoDB COMMENT='撰写';

CREATE TABLE paper_affiliation (
  `paper_id` INT NOT NULL COMMENT '论文ID',
  `researcher_id` INT NOT NULL COMMENT '研究人员ID',
  `institution_id` INT NOT NULL COMMENT '机构ID',
  PRIMARY KEY (paper_id,researcher_id,institution_id),
  FOREIGN KEY (paper_id,researcher_id) REFERENCES paper_writer (paper_id,researcher_id),
  FOREIGN KEY (institution_id) REFERENCES institution (institution_id)
) ENGINE=InnoDB COMMENT='署名机构';

CREATE TABLE paper_raw_affiliation (
  `paper_id` INT NOT NULL COMMENT '论文ID',
  `researcher_id` INT NOT NULL COMMENT '研究人员ID',
  `raw_name` VARCHAR(255) NOT NULL COMMENT '原始机构名',
  CHECK (CHAR_LENGTH(TRIM(raw_name)) > 0),
  PRIMARY KEY (paper_id,researcher_id,raw_name),
  FOREIGN KEY (paper_id,researcher_id) REFERENCES paper_writer (paper_id,researcher_id)
) ENGINE=InnoDB COMMENT='原始署名机构';

CREATE TABLE patent_inventor (
  `patent_id` INT NOT NULL COMMENT '专利ID',
  `researcher_id` INT NOT NULL COMMENT '研究人员ID',
  PRIMARY KEY (patent_id,researcher_id),
  FOREIGN KEY (patent_id) REFERENCES patent (patent_id),
  FOREIGN KEY (researcher_id) REFERENCES researcher (researcher_id)
) ENGINE=InnoDB COMMENT='发明';

CREATE TABLE patent_applicant_person (
  `patent_id` INT NOT NULL COMMENT '专利ID',
  `researcher_id` INT NOT NULL COMMENT '研究人员ID',
  PRIMARY KEY (patent_id,researcher_id),
  FOREIGN KEY (patent_id) REFERENCES patent (patent_id),
  FOREIGN KEY (researcher_id) REFERENCES researcher (researcher_id)
) ENGINE=InnoDB COMMENT='个人申请';

CREATE TABLE patent_applicant_org (
  `patent_id` INT NOT NULL COMMENT '专利ID',
  `institution_id` INT NOT NULL COMMENT '机构ID',
  PRIMARY KEY (patent_id,institution_id),
  FOREIGN KEY (patent_id) REFERENCES patent (patent_id),
  FOREIGN KEY (institution_id) REFERENCES institution (institution_id)
) ENGINE=InnoDB COMMENT='机构申请';

CREATE TABLE paper_topic (
  `paper_id` INT NOT NULL COMMENT '论文ID',
  `topic_id` INT NOT NULL COMMENT '技术主题ID',
  PRIMARY KEY (paper_id,topic_id),
  FOREIGN KEY (paper_id) REFERENCES paper (paper_id),
  FOREIGN KEY (topic_id) REFERENCES topic (topic_id)
) ENGINE=InnoDB COMMENT='论文主题';

CREATE TABLE paper_keyword (
  `paper_id` INT NOT NULL COMMENT '论文ID',
  `keyword_id` INT NOT NULL COMMENT '关键词ID',
  `word_freq` INT NULL COMMENT '词频',
  PRIMARY KEY (paper_id,keyword_id),
  CHECK (word_freq IS NULL OR word_freq>=1),
  FOREIGN KEY (paper_id) REFERENCES paper (paper_id),
  FOREIGN KEY (keyword_id) REFERENCES keyword (keyword_id)
) ENGINE=InnoDB COMMENT='论文关键词';

CREATE TABLE patent_topic (
  `patent_id` INT NOT NULL COMMENT '专利ID',
  `topic_id` INT NOT NULL COMMENT '技术主题ID',
  PRIMARY KEY (patent_id,topic_id),
  FOREIGN KEY (patent_id) REFERENCES patent (patent_id),
  FOREIGN KEY (topic_id) REFERENCES topic (topic_id)
) ENGINE=InnoDB COMMENT='专利主题';

CREATE TABLE patent_keyword (
  `patent_id` INT NOT NULL COMMENT '专利ID',
  `keyword_id` INT NOT NULL COMMENT '关键词ID',
  `word_freq` INT NULL COMMENT '词频',
  PRIMARY KEY (patent_id,keyword_id),
  CHECK (word_freq IS NULL OR word_freq>=1),
  FOREIGN KEY (patent_id) REFERENCES patent (patent_id),
  FOREIGN KEY (keyword_id) REFERENCES keyword (keyword_id)
) ENGINE=InnoDB COMMENT='专利关键词';

-- ============================================================
-- 二、六项查询
-- ============================================================
-- 每个查询独立运行，默认不限筛选。修改其 SET @... 参数行即可：
-- @topic 技术主题编号；@src 数据源编号（0 表示不限）
-- @q 题名片段（空字符串表示不限）
-- @d1、@d2 起止日期 YYYY-MM-DD（空字符串表示不限）
-- @clock 专利统计口径：申请 或 公开；论文始终按发表日统计
-- Q6 固定全库检查，不使用这些筛选参数。
-- WITH 是公共表表达式（CTE），不是 CREATE VIEW，不产生永久视图。

-- ============================================================
-- Q1 论文与专利检索
-- ============================================================
USE tech6;
SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;
SET @topic=0,@src=0,@q='',@d1='',@d2='',@clock='申请';
SET SESSION group_concat_max_len = 1048576;
WITH work_rows AS (
 SELECT '论文' kind,paper_id wid,paper_title title,publish_date dt,NULL disclosed,doi code,publish_medium medium FROM paper
 UNION ALL SELECT '专利',patent_id,patent_title,apply_date,public_date,patent_apply_id,public_notice_no FROM patent
),
topic_rows AS (
 SELECT '论文' kind,paper_id wid,topic_id FROM paper_topic
 UNION ALL SELECT '专利',patent_id,topic_id FROM patent_topic
),
source_rows AS (
 SELECT object_type kind,COALESCE(paper_id,patent_id) wid,source_id,source_locator FROM source_record
 WHERE paper_id IS NOT NULL OR patent_id IS NOT NULL
),
selected AS (
 SELECT w.*,IF(w.kind='专利' AND @clock='公开',w.disclosed,w.dt) event_day
 FROM work_rows w
 WHERE (@q='' OR LOCATE(@q,w.title)>0)
 AND (@topic=0 OR EXISTS (SELECT 1 FROM topic_rows t WHERE t.kind=w.kind AND t.wid=w.wid AND t.topic_id=@topic))
 AND (@src=0 OR EXISTS (SELECT 1 FROM source_rows s WHERE s.kind=w.kind AND s.wid=w.wid AND s.source_id=@src))
), works AS (
 SELECT * FROM selected WHERE (@d1='' OR event_day>=NULLIF(@d1,''))
 AND (@d2='' OR event_day<=NULLIF(@d2,''))
 AND (kind='论文' OR @clock='申请' OR event_day IS NOT NULL)
)
SELECT kind 类别,wid 编号,title 成果名称,dt 发表或申请日,disclosed 公开日,code DOI或申请号,medium 载体或公告号,
(SELECT GROUP_CONCAT(topic_name ORDER BY topic_id SEPARATOR '、') FROM topic_rows t JOIN topic USING(topic_id) WHERE t.kind=w.kind AND t.wid=w.wid) 技术主题,
(SELECT GROUP_CONCAT(DISTINCT data_source_name ORDER BY data_source_name SEPARATOR '、') FROM source_rows s JOIN data_source USING(source_id) WHERE s.kind=w.kind AND s.wid=w.wid) 数据来源
FROM works w ORDER BY event_day DESC,kind,wid;

-- ============================================================
-- Q2 技术发展趋势
-- ============================================================
USE tech6;
SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;
SET @topic=0,@src=0,@q='',@d1='',@d2='',@clock='申请';
SET SESSION group_concat_max_len = 1048576;
WITH work_rows AS (
 SELECT '论文' kind,paper_id wid,paper_title title,publish_date dt,NULL disclosed,doi code,publish_medium medium FROM paper
 UNION ALL SELECT '专利',patent_id,patent_title,apply_date,public_date,patent_apply_id,public_notice_no FROM patent
),
topic_rows AS (
 SELECT '论文' kind,paper_id wid,topic_id FROM paper_topic
 UNION ALL SELECT '专利',patent_id,topic_id FROM patent_topic
),
source_rows AS (
 SELECT object_type kind,COALESCE(paper_id,patent_id) wid,source_id,source_locator FROM source_record
 WHERE paper_id IS NOT NULL OR patent_id IS NOT NULL
),
selected AS (
 SELECT w.*,IF(w.kind='专利' AND @clock='公开',w.disclosed,w.dt) event_day
 FROM work_rows w
 WHERE (@q='' OR LOCATE(@q,w.title)>0)
 AND (@topic=0 OR EXISTS (SELECT 1 FROM topic_rows t WHERE t.kind=w.kind AND t.wid=w.wid AND t.topic_id=@topic))
 AND (@src=0 OR EXISTS (SELECT 1 FROM source_rows s WHERE s.kind=w.kind AND s.wid=w.wid AND s.source_id=@src))
), works AS (
 SELECT * FROM selected WHERE (@d1='' OR event_day>=NULLIF(@d1,''))
 AND (@d2='' OR event_day<=NULLIF(@d2,''))
 AND (kind='论文' OR @clock='申请' OR event_day IS NOT NULL)
)
SELECT YEAR(event_day) 年份,SUM(kind='论文') 论文数,SUM(kind='专利') 专利数
FROM works GROUP BY YEAR(event_day) ORDER BY 年份;

-- ============================================================
-- Q3 研究人员分析
-- ============================================================
USE tech6;
SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;
SET @topic=0,@src=0,@q='',@d1='',@d2='',@clock='申请';
SET SESSION group_concat_max_len = 1048576;
WITH work_rows AS (
 SELECT '论文' kind,paper_id wid,paper_title title,publish_date dt,NULL disclosed,doi code,publish_medium medium FROM paper
 UNION ALL SELECT '专利',patent_id,patent_title,apply_date,public_date,patent_apply_id,public_notice_no FROM patent
),
topic_rows AS (
 SELECT '论文' kind,paper_id wid,topic_id FROM paper_topic
 UNION ALL SELECT '专利',patent_id,topic_id FROM patent_topic
),
source_rows AS (
 SELECT object_type kind,COALESCE(paper_id,patent_id) wid,source_id,source_locator FROM source_record
 WHERE paper_id IS NOT NULL OR patent_id IS NOT NULL
),
edge_rows AS (
 SELECT '论文' kind,w.paper_id wid,'撰写' relation_name,w.researcher_id,a.institution_id,w.signed_name signature
 FROM paper_writer w LEFT JOIN paper_affiliation a USING(paper_id,researcher_id)
 UNION ALL SELECT '专利',patent_id,'发明',researcher_id,NULL,NULL FROM patent_inventor
 UNION ALL SELECT '专利',patent_id,'个人申请',researcher_id,NULL,NULL FROM patent_applicant_person
 UNION ALL SELECT '专利',patent_id,'机构申请',NULL,institution_id,NULL FROM patent_applicant_org
),
selected AS (
 SELECT w.*,IF(w.kind='专利' AND @clock='公开',w.disclosed,w.dt) event_day
 FROM work_rows w
 WHERE (@q='' OR LOCATE(@q,w.title)>0)
 AND (@topic=0 OR EXISTS (SELECT 1 FROM topic_rows t WHERE t.kind=w.kind AND t.wid=w.wid AND t.topic_id=@topic))
 AND (@src=0 OR EXISTS (SELECT 1 FROM source_rows s WHERE s.kind=w.kind AND s.wid=w.wid AND s.source_id=@src))
), works AS (
 SELECT * FROM selected WHERE (@d1='' OR event_day>=NULLIF(@d1,''))
 AND (@d2='' OR event_day<=NULLIF(@d2,''))
 AND (kind='论文' OR @clock='申请' OR event_day IS NOT NULL)
)
SELECT r.researcher_id 人员编号,r.standard_name 研究人员,COUNT(DISTINCT w.wid) 发文量,
GROUP_CONCAT(DISTINCT CONCAT(i.inst_name,' #',i.institution_id) ORDER BY i.inst_name SEPARATOR '、') 相关署名机构
FROM works w JOIN edge_rows e USING(kind,wid)
JOIN researcher r USING(researcher_id) LEFT JOIN institution i USING(institution_id)
WHERE w.kind='论文' GROUP BY r.researcher_id,r.standard_name
ORDER BY 发文量 DESC,人员编号;

-- ============================================================
-- Q4 机构合作分析
-- ============================================================
USE tech6;
SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;
SET @topic=0,@src=0,@q='',@d1='',@d2='',@clock='申请';
SET SESSION group_concat_max_len = 1048576;
WITH work_rows AS (
 SELECT '论文' kind,paper_id wid,paper_title title,publish_date dt,NULL disclosed,doi code,publish_medium medium FROM paper
 UNION ALL SELECT '专利',patent_id,patent_title,apply_date,public_date,patent_apply_id,public_notice_no FROM patent
),
topic_rows AS (
 SELECT '论文' kind,paper_id wid,topic_id FROM paper_topic
 UNION ALL SELECT '专利',patent_id,topic_id FROM patent_topic
),
source_rows AS (
 SELECT object_type kind,COALESCE(paper_id,patent_id) wid,source_id,source_locator FROM source_record
 WHERE paper_id IS NOT NULL OR patent_id IS NOT NULL
),
org_rows AS (
 SELECT DISTINCT '论文' kind,paper_id wid,institution_id FROM paper_affiliation
 UNION ALL SELECT '专利',patent_id,institution_id FROM patent_applicant_org
),
selected AS (
 SELECT w.*,IF(w.kind='专利' AND @clock='公开',w.disclosed,w.dt) event_day
 FROM work_rows w
 WHERE (@q='' OR LOCATE(@q,w.title)>0)
 AND (@topic=0 OR EXISTS (SELECT 1 FROM topic_rows t WHERE t.kind=w.kind AND t.wid=w.wid AND t.topic_id=@topic))
 AND (@src=0 OR EXISTS (SELECT 1 FROM source_rows s WHERE s.kind=w.kind AND s.wid=w.wid AND s.source_id=@src))
), works AS (
 SELECT * FROM selected WHERE (@d1='' OR event_day>=NULLIF(@d1,''))
 AND (@d2='' OR event_day<=NULLIF(@d2,''))
 AND (kind='论文' OR @clock='申请' OR event_day IS NOT NULL)
)
SELECT CONCAT(i.inst_name,' #',i.institution_id) 机构甲,CONCAT(j.inst_name,' #',j.institution_id) 机构乙,
IF(w.kind='论文','共同发文','共同申请') 合作类型,w.wid 成果编号,w.title 相关成果,w.event_day 统计日期
FROM works w JOIN org_rows a USING(kind,wid)
JOIN org_rows b ON a.kind=b.kind AND a.wid=b.wid AND a.institution_id<b.institution_id
JOIN institution i ON a.institution_id=i.institution_id JOIN institution j ON b.institution_id=j.institution_id
ORDER BY 机构甲,机构乙,统计日期;

-- ============================================================
-- Q5 跨源关联查询
-- ============================================================
USE tech6;
SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;
SET @topic=0,@src=0,@q='',@d1='',@d2='',@clock='申请';
SET SESSION group_concat_max_len = 1048576;
WITH work_rows AS (
 SELECT '论文' kind,paper_id wid,paper_title title,publish_date dt,NULL disclosed,doi code,publish_medium medium FROM paper
 UNION ALL SELECT '专利',patent_id,patent_title,apply_date,public_date,patent_apply_id,public_notice_no FROM patent
),
topic_rows AS (
 SELECT '论文' kind,paper_id wid,topic_id FROM paper_topic
 UNION ALL SELECT '专利',patent_id,topic_id FROM patent_topic
),
source_rows AS (
 SELECT object_type kind,COALESCE(paper_id,patent_id) wid,source_id,source_locator FROM source_record
 WHERE paper_id IS NOT NULL OR patent_id IS NOT NULL
),
edge_rows AS (
 SELECT '论文' kind,w.paper_id wid,'撰写' relation_name,w.researcher_id,a.institution_id,w.signed_name signature
 FROM paper_writer w LEFT JOIN paper_affiliation a USING(paper_id,researcher_id)
 UNION ALL SELECT '专利',patent_id,'发明',researcher_id,NULL,NULL FROM patent_inventor
 UNION ALL SELECT '专利',patent_id,'个人申请',researcher_id,NULL,NULL FROM patent_applicant_person
 UNION ALL SELECT '专利',patent_id,'机构申请',NULL,institution_id,NULL FROM patent_applicant_org
),
selected AS (
 SELECT w.*,IF(w.kind='专利' AND @clock='公开',w.disclosed,w.dt) event_day
 FROM work_rows w
 WHERE (@q='' OR LOCATE(@q,w.title)>0)
 AND (@topic=0 OR EXISTS (SELECT 1 FROM topic_rows t WHERE t.kind=w.kind AND t.wid=w.wid AND t.topic_id=@topic))
 AND (@src=0 OR EXISTS (SELECT 1 FROM source_rows s WHERE s.kind=w.kind AND s.wid=w.wid AND s.source_id=@src))
), works AS (
 SELECT * FROM selected WHERE (@d1='' OR event_day>=NULLIF(@d1,''))
 AND (@d2='' OR event_day<=NULLIF(@d2,''))
 AND (kind='论文' OR @clock='申请' OR event_day IS NOT NULL)
)
SELECT t.topic_name 主题,w.kind 类别,w.wid 编号,w.title 成果名称,e.relation_name 关系,
CONCAT(r.standard_name,' #',r.researcher_id) 人员,e.signature 原署名,
CONCAT(i.inst_name,' #',i.institution_id) 机构,d.data_source_name 来源,s.source_locator 源记录
FROM works w JOIN topic_rows x USING(kind,wid) JOIN topic t USING(topic_id)
LEFT JOIN edge_rows e USING(kind,wid) LEFT JOIN researcher r USING(researcher_id)
LEFT JOIN institution i USING(institution_id) LEFT JOIN source_rows s USING(kind,wid)
LEFT JOIN data_source d USING(source_id)
WHERE (@topic=0 OR x.topic_id=@topic)
ORDER BY 主题,类别,编号,关系,人员,机构,源记录;

-- ============================================================
-- Q6 数据质量检查
-- ============================================================
USE tech6;
SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;
SET @topic=0,@src=0,@q='',@d1='',@d2='',@clock='申请';
SET SESSION group_concat_max_len = 1048576;
WITH work_rows AS (
 SELECT '论文' kind,paper_id wid,paper_title title,publish_date dt,NULL disclosed,doi code,publish_medium medium FROM paper
 UNION ALL SELECT '专利',patent_id,patent_title,apply_date,public_date,patent_apply_id,public_notice_no FROM patent
),
source_rows AS (
 SELECT object_type kind,COALESCE(paper_id,patent_id) wid,source_id,source_locator FROM source_record
 WHERE paper_id IS NOT NULL OR patent_id IS NOT NULL
),
review_rows AS (
 SELECT s.*,d.data_source_name,COALESCE(paper_id,patent_id,researcher_id,institution_id) target_id,
 CASE WHEN verify_status='待核验' THEN '待核验'
 WHEN COALESCE(paper_id,patent_id,researcher_id,institution_id) IS NULL THEN '已核验未匹配'
 ELSE '已匹配' END match_state FROM source_record s JOIN data_source d USING(source_id)
),
nameset AS (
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
UNION ALL SELECT '成果无来源',wid,title,NULL,kind FROM work_rows w WHERE NOT EXISTS(SELECT 1 FROM source_rows s WHERE s.kind=w.kind AND s.wid=w.wid)
UNION ALL SELECT match_state,source_locator,original_name,NULL,CONCAT_WS(' · ',object_type,data_source_name,verify_basis)
FROM review_rows WHERE target_id IS NULL
ORDER BY 问题,编号,对照编号,对象;
