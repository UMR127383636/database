# 数据库完整性、鲁棒性与第三范式审查

## 设计与范围
本库用于生成式人工智能领域科技情报课程项目。统一实体、原始来源记录及关系表独立存储，20 张基本表与 6 个视图保持不变。另有 1 个核验触发器和 1 个年度趋势存储过程。Q1–Q5 仅纳入有已核验来源的成果，Q6 扫描全库。通过以下约束和测试验证设计，不将模拟数据视为真实科研统计。

## 第三范式（3NF）检查
以题目给出的业务语义确定函数依赖。1NF 要求字段是当前业务粒度下的单值；2NF 要求非主属性完全依赖候选键；3NF 要求每个非平凡函数依赖 X → A 的决定因素 X 是超键，或 A 是主属性。表内可能存在多个候选键，不仅检查主键。

| 基本表 | 主键或组合主键 | 主要函数依赖与说明 |
|---|---|---|
| data_source | source_id | source_id → 名称、来源类型、覆盖范围；唯一且非空的名称也是候选键 |
| paper | paper_id | paper_id → DOI、标题、发表日期、摘要、载体；已知 DOI 唯一 |
| patent | patent_id | patent_id → 申请标识、名称、申请日、公开日、公告号、摘要；申请标识是候选键，已知公告号唯一 |
| researcher | researcher_id | researcher_id → 标准姓名、ORCID；已知 ORCID 唯一 |
| institution | institution_id | institution_id → 标准机构名、地区、ROR；已知 ROR 唯一 |
| topic | topic_id | topic_id → 主题名称、说明；唯一非空主题名也是候选键 |
| keyword | keyword_id | keyword_id → 规范关键词、说明；唯一非空规范关键词也是候选键 |
| source_record | source_locator | source_locator → 原始信息、记录类型、核验状态、核验方式、核验依据及关联目标；(source_id,inner_record_id) 也是候选键 |
| researcher_alias | (researcher_id,alias_name) | 每个别名单独一行，无非键属性 |
| institution_alias | (institution_id,alias_name) | 每个别名单独一行，无非键属性 |
| paper_writer | (paper_id,researcher_id) | (paper_id,researcher_id) → author_order,signed_name；(paper_id,author_order) 也是候选键；署名是该论文中的原始形式 |
| paper_affiliation | (paper_id,researcher_id,institution_id) | 一行对应一个论文作者的署名机构；无非键属性 |
| paper_raw_affiliation | (paper_id,researcher_id,raw_name) | 一行对应一个原始署名机构；无非键属性 |
| patent_inventor | (patent_id,researcher_id) | 一行对应一个发明关系；无非键属性 |
| patent_applicant_person | (patent_id,researcher_id) | 一行对应一个个人申请关系；无非键属性 |
| patent_applicant_org | (patent_id,institution_id) | 一行对应一个机构申请关系；无非键属性 |
| paper_topic | (paper_id,topic_id) | 无非键属性 |
| patent_topic | (patent_id,topic_id) | 无非键属性 |
| paper_keyword | (paper_id,keyword_id) | (paper_id,keyword_id) → word_freq；词频是该成果内该词的频次 |
| patent_keyword | (patent_id,keyword_id) | (patent_id,keyword_id) → word_freq；词频是该成果内该词的频次 |

说明：
- 已知自然标识受 UNIQUE 约束，允许未知值 NULL 的自然标识不作为整个关系的候选键。重名不是函数依赖，不将人员名称或机构名称设为唯一。
- 作者、申请人、机构、主题、关键词、别名均以关联表表示，不在规范实体列中存储 ID 列表。覆盖年份、地域、文献范围及原始内容是描述性元数据，不作为可拆分关联 ID 或独立枚举成员参与统计；如未来需要按覆盖范围的单个成员检索，应再将描述拆成独立关系。本题只要求记录覆盖范围。
- 作者署名和标准姓名的业务语义不同，同一人可以在不同论文中使用不同署名。原始源记录中的名称、内容也不是规范标题或规范名称的副本，而是可追溯的原始值。
- object_type 是源记录原始分类，即使尚未匹配亦存在，不由规范实体的名称推导。CHECK 保证匹配后的分类、目标外键和核验状态一致。match_state 在视图中派生，不物理重复存储。
- 规范实体与来源信息通过 source_id 与关联目标建立联系，不在源记录内另存数据源名称、规范实体名称等从其他表直接决定的属性。
- 因此在本题明确的业务函数依赖与字段粒度下，基本表满足 1NF、2NF、3NF。查询视图为分析结果，可连接、聚合；不能以其展示字段重复为由认定基本表不符合范式。3NF 是逻辑设计判断，测试通过不能代替函数依赖分析。

## 完整性与鲁棒性
| 项目 | 实现 |
|---|---|
| 实体完整性 | 所有基本表有主键，核心实体采用代理键 |
| 参照完整性 | 外键约束防止孤立联系，署名机构关联论文作者组合键；默认 RESTRICT 阻止删除仍被引用的记录 |
| 域完整性 | NOT NULL、类型、ENUM、正位次和词频、非空白字段及日期先后 CHECK |
| 业务唯一性 | 自然键、源内编号联合唯一、作者位次及关系组合键约束 |
| 多源身份核验 | 至多一个同类目标，待核验不可有目标，已核验必有依据，允许已核验未匹配。无目标时核验方式为空，存在目标时必须选择允许的核验方式 |
| 缺失数据 | 未知 DOI/ORCID/ROR、公告号、公开日期等保留 NULL；尚无必要核心字段的原始记录可继续留在源记录中 |
| 事务 | 模拟数据和维护使用事务；核验操作加行锁，示例回滚；DDL 可能隐式提交，初始化只在不存在的 tech6 上执行 |
| 会话与导入 | 建库、可选示例数据、维护和应用连接均明确启用严格模式及外键、唯一性检查；样例插入明确列名 |
| 统计 | 以规范 ID 去重，区分发表、申请、公开日期；使用 GROUP_CONCAT 的查询设置长度上限 |
| 安全边界 | SQL 与应用只用于本机教学，不能防止拥有 ALTER/DROP 或关闭外键检查权限的管理员绕过约束；禁止对真实生产数据库直接运行课程初始化 |
| 数据质量 | Q6 报告疑似重复、缺失及未匹配记录，并按成果类型和规范 ID 展示多个不同来源的收录信息 |

## 来源核验与统计口径

- 数据库约束 chk_source_evidence 要求已匹配的源记录具有明确的核验方式及依据，拒绝“仅名称相同”等常见的无效依据。待核验和已核验未匹配均不绑定目标，也不填写匹配方式。
- Flask 核验页面另行检查标识符与目标实体是否一致，或要求提供两项不同的比对信息、原始资料出处与核对结果。人工核验的真实性仍依赖核验人。通过 SQL 批量导入时应在导入前执行同等核查。
- v_source 只保留已核验、已填写匹配方式并指向论文或专利的源记录。Q1–Q5 通过 EXISTS 筛选，避免同一成果因多个来源重复计数。Q5 的每行展示关联组合，行数不等于成果数。
- Q6 保留缺少来源的成果。不同论文 ID 的同题名记录列为疑似重复，同一成果有两个及以上不同来源时报告跨源收录。两类提示可以同时出现。例如样例论文 1 有两个来源，另有待与其区分的同题名论文 4。
- 旧版升级步骤见 README.md。核验方式是针对单条源记录得出的结论，原有候选键及 20 张基本表的划分保持不变。

## 两个数据库对象

- `trg_verify_identifier` 在源记录 UPDATE 通过外键和 CHECK 校验后执行。当选择标识符比对并新增或变更关联目标、方式或依据时，按对象类型查目标表，使用 FOR SHARE 读取对应标识符。若标识缺失或不符，SIGNAL 使 InnoDB 回滚本次语句。只更改批次等元数据时不复核旧依据。此规则不追溯旧数据，也不覆盖直接 INSERT。没有额外日志表。
- `get_topic_trend` 在调用者权限下执行 Q2。参数化传入主题、来源、标题、日期范围和专利时间口径。EXISTS 检查来源和主题，不放大成果行数。空的专利公开日只在按公开统计时排除。Q2 直接执行 CALL，前端由 db.py 传入条件并消费存储过程返回的结果集。

## 复核方法
MySQL 8.0.46 实测。在独立空环境执行数据库初始化；若要验收测试，使用 app.py --init --demo 或在空库中执行 tests/demo_data.sql。运行 python -m tests.verify_integrity 验证数据库约束及合法边界；所有测试 DML 回滚（自增编号可能产生空洞）。另可运行 python -m tests.verify 验证网页与系统。结果见 docs/validation.txt。
