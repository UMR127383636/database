-- 面向科技情报分析的多源数据融合与知识关联数据库系统设计
-- 第六组 / 生成式人工智能 / MySQL 8.0.16 及以上（8.0.46 已验证）
-- 使用 MySQL Workbench 打开此文件；确认 tech6 数据库不存在后执行全文一次。
-- 已有 tech6 时不要重复执行初始化部分；禁止在现有数据库中盲目重导。
-- 所有数据均为教学模拟数据，不代表真实科研成果。
-- 和仓库 sql/ 内的分文件版本一致。严格会话设置、显式插入列、独立查询聚合长度。
SET SESSION sql_mode = 'STRICT_TRANS_TABLES,NO_ZERO_DATE,NO_ZERO_IN_DATE,ONLY_FULL_GROUP_BY,NO_ENGINE_SUBSTITUTION';
SET SESSION group_concat_max_len = 1048576;
SET SESSION foreign_key_checks = 1;
SET SESSION unique_checks = 1;

-- ============================================================
-- 建库及表结构（20 张基本表）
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
-- 测试数据（虚构，覆盖边界条件）
-- ============================================================
USE tech6;
-- 教学模拟数据。仅在新建空库中执行一次，文献、标识和来源均为虚构。
SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;
SET SESSION sql_mode = 'STRICT_TRANS_TABLES,NO_ZERO_DATE,NO_ZERO_IN_DATE,ONLY_FULL_GROUP_BY,NO_ENGINE_SUBSTITUTION';
SET SESSION foreign_key_checks = 1;
SET SESSION unique_checks = 1;
START TRANSACTION;
INSERT INTO data_source (source_id, data_source_name, source_type, coverage_scope, coverage_year, coverage_doc_type, coverage_region) VALUES
(1,'学术文献库','公开数据库','生成式人工智能文献及作者','2022–2026','论文、人员、机构','全球'),
(2,'实验室汇交','数据文件','合作单位自报成果','2023–2026','论文、专利、人员、机构','中国'),
(3,'专利公报样本','采集批次','公开申请节选','2022–2026','专利','中国');
INSERT INTO paper (paper_id, doi, paper_title, publish_date, abstract, publish_medium) VALUES
(1,'10.0000/demo.01','低资源场景下的检索增强生成','2023-05-01','比较检索与生成联合训练的效果。','智能计算学报'),
(2,NULL,'多模态大模型的视觉对齐','2024-11-05',NULL,'视觉计算年会'),
(3,'10.0000/demo.03','检索增强生成的事实一致性评估','2025-02-20',NULL,'智能计算学报'),
(4,NULL,'低资源场景下的检索增强生成','2023-05-01',NULL,NULL),
(5,NULL,'长文本检索中的分块方法','2025-06-09',NULL,'语言计算年会'),
(6,NULL,'多模态生成的安全评测','2026-01-10',NULL,'模型评测论坛');
INSERT INTO patent (patent_id, patent_apply_id, patent_title, apply_date, public_date, public_notice_no, abstract) VALUES
(1,'DEMO-A01','知识库增量检索方法','2023-09-01','2024-02-10','DEMO-N01',NULL),
(2,'DEMO-A02','跨模态检索增强装置','2024-11-02','2025-04-09','DEMO-N02',NULL),
(3,'DEMO-A03','生成结果溯源方法','2025-12-20',NULL,NULL,NULL),
(4,'DEMO-A04','视觉对齐训练方法','2025-02-01','2026-01-02','DEMO-N04',NULL);
INSERT INTO researcher (researcher_id, standard_name, orcid) VALUES (1,'林遥','DEMO-R01'),(2,'陈晨',NULL),(3,'周宁','DEMO-R03'),(4,'陈晨',NULL),(5,'刘可',NULL);
INSERT INTO institution (institution_id, inst_name, location, ror) VALUES (1,'北辰大学','北京','DEMO-I01'),(2,'云岚研究院','上海',NULL),(3,'澄海科技','深圳',NULL),(4,'北辰大学','未详',NULL);
INSERT INTO researcher_alias (researcher_id, alias_name) VALUES(1,'Yao Lin'),(1,'Lin Y.'),(2,'Chen Chen');
INSERT INTO institution_alias (institution_id, alias_name) VALUES(1,'北辰学院'),(1,'北辰大'),(2,'Yunlan Institute'),(4,'北辰大');
INSERT INTO topic (topic_id, topic_name, topic_desc) VALUES (1,'检索增强生成','外部证据辅助生成'),(2,'多模态学习','跨模态表示与生成'),(3,'模型评测','评估生成结果质量');
INSERT INTO keyword (keyword_id, std_keyword, keyword_desc) VALUES(1,'向量检索',NULL),(2,'视觉对齐',NULL),(3,'事实性',NULL);
INSERT INTO paper_writer (paper_id, researcher_id, author_order, signed_name) VALUES(1,1,1,'Yao Lin'),(1,2,2,'陈晨'),(2,1,2,'林遥'),(2,3,1,'周宁'),(3,1,1,'Lin Y.'),(3,3,2,'周宁'),(4,4,1,'陈晨'),(5,1,1,'林遥'),(6,5,1,'刘可');
INSERT INTO paper_affiliation (paper_id, researcher_id, institution_id) VALUES(1,1,1),(1,1,2),(1,2,2),(2,1,3),(2,3,2),(3,1,3),(3,3,1),(5,1,1),(6,5,2);
INSERT INTO paper_raw_affiliation (paper_id, researcher_id, raw_name) VALUES(1,1,'北辰学院'),(1,1,'Yunlan Institute'),(4,4,'北辰大'),(2,1,'澄海科技');
INSERT INTO patent_inventor (patent_id, researcher_id) VALUES(1,1),(1,2),(2,3),(3,5),(4,5);
INSERT INTO patent_applicant_person (patent_id, researcher_id) VALUES(1,3),(1,5),(3,2);
INSERT INTO patent_applicant_org (patent_id, institution_id) VALUES(1,1),(1,2),(2,2),(2,3),(4,3);
INSERT INTO paper_topic (paper_id, topic_id) VALUES(1,1),(2,2),(3,1),(3,3),(5,1),(6,2),(6,3);
INSERT INTO patent_topic (patent_id, topic_id) VALUES(1,1),(2,1),(2,2),(3,1),(3,3),(4,2);
INSERT INTO paper_keyword (paper_id, keyword_id, word_freq) VALUES(1,1,4),(2,2,5),(3,3,2),(3,1,NULL),(5,1,2);
INSERT INTO patent_keyword (patent_id, keyword_id, word_freq) VALUES(1,1,2),(2,2,3),(4,2,NULL);
INSERT INTO source_record(source_id,inner_record_id,object_type,original_name,paper_id,verify_status,verify_basis,collect_batch)
SELECT 1,CONCAT('P',paper_id),'论文',paper_title,paper_id,'已核验','题名、作者和日期逐项比对','A' FROM paper WHERE paper_id<>4 ORDER BY paper_id;
INSERT INTO source_record(source_id,inner_record_id,object_type,original_name,patent_id,verify_status,verify_basis,collect_batch)
SELECT IF(patent_id=3,2,3),patent_apply_id,'专利',patent_title,patent_id,'已核验','申请标识一致','B' FROM patent ORDER BY patent_id;
INSERT INTO source_record (source_locator, source_id, inner_record_id, source_url, object_type, original_name, original_content, collect_batch, verify_status, paper_id, patent_id, researcher_id, institution_id, verify_basis) VALUES
(30,2,'P1','https://example.org/p1','论文','低资源场景下的检索增强生成','作者 Yao Lin','C','已核验',1,NULL,NULL,NULL,'DOI 一致'),
(31,2,'P4',NULL,'论文','低资源场景下的检索增强生成',NULL,'C','已核验',4,NULL,NULL,NULL,'汇交作者已确认独立条目，跨库重复性待复查'),
(32,1,'R1',NULL,'人员','Yao Lin',NULL,'A','已核验',NULL,NULL,1,NULL,'ORCID 一致'),
(33,1,'I1',NULL,'机构','北辰学院',NULL,'A','已核验',NULL,NULL,NULL,1,'ROR 与更名档案一致'),
(34,2,'I2',NULL,'机构','北辰大','缺少地址','C','待核验',NULL,NULL,NULL,NULL,NULL),
(35,2,'R2',NULL,'人员','陈晨',NULL,'C','已核验',NULL,NULL,NULL,NULL,'同名且缺少单位，暂无法确定'),
(36,2,'X6',NULL,'论文','多模态生成的安全评测',NULL,'C','待核验',NULL,NULL,NULL,NULL,NULL),
(37,2,'A2',NULL,'专利','跨模态检索增强装置',NULL,'C','已核验',NULL,2,NULL,NULL,'申请号一致');
COMMIT;

-- ============================================================
-- 查询视图（6 个）
-- ============================================================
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

-- ============================================================
-- Q1 论文与专利检索
-- ============================================================
-- 参数：@topic 和 @src 用编号（0 表示不限）；@q 为标题片段。
-- @d1 和 @d2 为起止日期（YYYY-MM-DD，空字符串表示不限），含边界。
-- @clock 选择 '申请' 或 '公开'；论文始终按发表日统计。
-- 示例：先将 @topic 改为 1，再单独执行该段。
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

-- ============================================================
-- Q2 技术发展趋势
-- ============================================================
-- 参数：@topic 和 @src 用编号（0 表示不限）；@q 为标题片段。
-- @d1 和 @d2 为起止日期（YYYY-MM-DD，空字符串表示不限），含边界。
-- @clock 选择 '申请' 或 '公开'；论文始终按发表日统计。
-- 示例：先将 @topic 改为 1，再单独执行该段。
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
SELECT YEAR(event_day) 年份,SUM(kind='论文') 论文数,SUM(kind='专利') 专利数
FROM works GROUP BY YEAR(event_day) ORDER BY 年份;

-- ============================================================
-- Q3 研究人员分析
-- ============================================================
-- 参数：@topic 和 @src 用编号（0 表示不限）；@q 为标题片段。
-- @d1 和 @d2 为起止日期（YYYY-MM-DD，空字符串表示不限），含边界。
-- @clock 选择 '申请' 或 '公开'；论文始终按发表日统计。
-- 示例：先将 @topic 改为 1，再单独执行该段。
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

-- ============================================================
-- Q4 机构合作分析
-- ============================================================
-- 参数：@topic 和 @src 用编号（0 表示不限）；@q 为标题片段。
-- @d1 和 @d2 为起止日期（YYYY-MM-DD，空字符串表示不限），含边界。
-- @clock 选择 '申请' 或 '公开'；论文始终按发表日统计。
-- 示例：先将 @topic 改为 1，再单独执行该段。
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

-- ============================================================
-- Q5 跨源关联查询
-- ============================================================
-- 参数：@topic 和 @src 用编号（0 表示不限）；@q 为标题片段。
-- @d1 和 @d2 为起止日期（YYYY-MM-DD，空字符串表示不限），含边界。
-- @clock 选择 '申请' 或 '公开'；论文始终按发表日统计。
-- 示例：先将 @topic 改为 1，再单独执行该段。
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

-- ============================================================
-- Q6 数据质量检查
-- ============================================================
-- 固定全库检查；疑似重复提示供人工复核，记录仍保持原编号。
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

-- ============================================================
-- 查询成果详情与核验示例（核验操作最后回滚）
-- ============================================================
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

-- ============================================================
-- 20 张表的插入语句模板（注释，需要时再填写并执行）
-- ============================================================
USE tech6;
SET NAMES utf8mb4 COLLATE utf8mb4_unicode_ci;
-- 所有模板均已注释。按列替换问号并取消对应行注释后单独执行。
-- 数据源
-- INSERT INTO data_source (data_source_name, source_type, coverage_scope, coverage_year, coverage_doc_type, coverage_region) VALUES (?, ?, ?, ?, ?, ?);
-- 论文
-- INSERT INTO paper (doi, paper_title, publish_date, abstract, publish_medium) VALUES (?, ?, ?, ?, ?);
-- 专利
-- INSERT INTO patent (patent_apply_id, patent_title, apply_date, public_date, public_notice_no, abstract) VALUES (?, ?, ?, ?, ?, ?);
-- 研究人员
-- INSERT INTO researcher (standard_name, orcid) VALUES (?, ?);
-- 机构
-- INSERT INTO institution (inst_name, location, ror) VALUES (?, ?, ?);
-- 技术主题
-- INSERT INTO topic (topic_name, topic_desc) VALUES (?, ?);
-- 关键词
-- INSERT INTO keyword (std_keyword, keyword_desc) VALUES (?, ?);
-- 源记录
-- INSERT INTO source_record (source_id, inner_record_id, source_url, object_type, original_name, original_content, collect_batch, verify_status, paper_id, patent_id, researcher_id, institution_id, verify_basis) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
-- 人员别名
-- INSERT INTO researcher_alias (researcher_id, alias_name) VALUES (?, ?);
-- 机构简称或曾用名
-- INSERT INTO institution_alias (institution_id, alias_name) VALUES (?, ?);
-- 撰写
-- INSERT INTO paper_writer (paper_id, researcher_id, author_order, signed_name) VALUES (?, ?, ?, ?);
-- 署名机构
-- INSERT INTO paper_affiliation (paper_id, researcher_id, institution_id) VALUES (?, ?, ?);
-- 原始署名机构
-- INSERT INTO paper_raw_affiliation (paper_id, researcher_id, raw_name) VALUES (?, ?, ?);
-- 发明
-- INSERT INTO patent_inventor (patent_id, researcher_id) VALUES (?, ?);
-- 个人申请
-- INSERT INTO patent_applicant_person (patent_id, researcher_id) VALUES (?, ?);
-- 机构申请
-- INSERT INTO patent_applicant_org (patent_id, institution_id) VALUES (?, ?);
-- 论文主题
-- INSERT INTO paper_topic (paper_id, topic_id) VALUES (?, ?);
-- 论文关键词
-- INSERT INTO paper_keyword (paper_id, keyword_id, word_freq) VALUES (?, ?, ?);
-- 专利主题
-- INSERT INTO patent_topic (patent_id, topic_id) VALUES (?, ?);
-- 专利关键词
-- INSERT INTO patent_keyword (patent_id, keyword_id, word_freq) VALUES (?, ?, ?);
