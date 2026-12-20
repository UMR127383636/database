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
INSERT INTO source_record(source_id,inner_record_id,object_type,original_name,paper_id,verify_status,verify_basis,verify_method,collect_batch)
SELECT 1,CONCAT('P',paper_id),'论文',paper_title,paper_id,'已核验','题名、作者和日期逐项比对','多字段比对','A' FROM paper WHERE paper_id<>4 ORDER BY paper_id;
INSERT INTO source_record(source_id,inner_record_id,object_type,original_name,patent_id,verify_status,verify_basis,verify_method,collect_batch)
SELECT IF(patent_id=3,2,3),patent_apply_id,'专利',patent_title,patent_id,'已核验','申请标识一致','标识符比对','B' FROM patent ORDER BY patent_id;
INSERT INTO source_record (source_locator, source_id, inner_record_id, source_url, object_type, original_name, original_content, collect_batch, verify_status, paper_id, patent_id, researcher_id, institution_id, verify_basis, verify_method) VALUES
(30,2,'P1','https://example.org/p1','论文','低资源场景下的检索增强生成','作者 Yao Lin','C','已核验',1,NULL,NULL,NULL,'DOI 一致','标识符比对'),
(31,2,'P4',NULL,'论文','低资源场景下的检索增强生成',NULL,'C','已核验',4,NULL,NULL,NULL,'汇交作者已确认独立条目，跨库重复性待复查','原始资料核对'),
(32,1,'R1',NULL,'人员','Yao Lin',NULL,'A','已核验',NULL,NULL,1,NULL,'ORCID 一致','标识符比对'),
(33,1,'I1',NULL,'机构','北辰学院',NULL,'A','已核验',NULL,NULL,NULL,1,'ROR 与更名档案一致','标识符比对'),
(34,2,'I2',NULL,'机构','北辰大','缺少地址','C','待核验',NULL,NULL,NULL,NULL,NULL,NULL),
(35,2,'R2',NULL,'人员','陈晨',NULL,'C','已核验',NULL,NULL,NULL,NULL,'同名且缺少单位，暂无法确定',NULL),
(36,2,'X6',NULL,'论文','多模态生成的安全评测',NULL,'C','待核验',NULL,NULL,NULL,NULL,NULL,NULL),
(37,2,'A2',NULL,'专利','跨模态检索增强装置',NULL,'C','已核验',NULL,2,NULL,NULL,'申请号一致','标识符比对');
COMMIT;
