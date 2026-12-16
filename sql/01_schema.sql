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
