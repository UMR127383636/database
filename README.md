# 知源｜生成式人工智能科技情报数据库（第六组）

围绕老师规定的业务规则、边界条件及 Q1–Q6，使用 MySQL + Flask + HTML 实现本地数据库系统。正式初始化**默认为空库**，不推断缺失数据、不仅凭同名合并实体。

## 项目文件

| 文件 | 用途 |
| --- | --- |
| database.sql | 唯一的正式 SQL 文件：建库、20 张基本表、完整性约束、6 个视图及 Q1–Q6 |
| upgrade.py | 已有 tech6 库的核验字段、约束及视图升级工具 |
| app.py | Flask 后端：网页路由、参数接收、维护与核验 |
| evidence.py | 来源核验的可选字段、数据库比对及依据保存规则 |
| db.py | 数据库连接、读取 database.sql 查询段及执行查询 |
| schema.json | 数据维护界面的字段定义 |
| templates/、static/ | 本地网页前端 |
| start.bat、requirements.txt | Windows 启动及依赖 |
| tests/ | 可选教学样例及验收脚本，不在默认启动时导入 |
| index.html | GitHub Pages 静态只读演示（模拟快照，非真实 MySQL） |

## 本地运行（Windows）

1. 安装 MySQL Server 8.0.16+（建议 8.0.46）、MySQL Workbench、Python 3.10+。启动 MySQL 服务。
2. 下载仓库 ZIP 并解压。启动前确认本地是否已存在 tech6。
3. 双击 start.bat，输入 MySQL 用户名（默认 root）。首次创建空库选 Y，输入自己的 MySQL 密码；已经建立完整库后选 N。
4. 启动后浏览器打开 http://127.0.0.1:8080/ 。关闭时按 Ctrl+C。
5. 空库会显示暂无记录。可以先在 Workbench 插入真实数据，或通过数据维护界面录入实体、关系和来源。核验操作要求提供依据；不确定实体可保留未核验或已核验未匹配。

## 已有 tech6 的升级步骤

新建空库直接使用新版 database.sql。已安装上一版 20 张表的用户，请先备份 tech6 并停止应用及其他写入，保留旧版代码和备份以便恢复。不要删除原库或再次执行初始化。更新代码后，在项目目录的 PowerShell 中运行以下命令（已用 start.bat 安装依赖）。

```powershell
.\.venv\Scripts\python.exe upgrade.py
.\.venv\Scripts\python.exe upgrade.py --apply
```

第一条命令只读检查。第二条会提示逐条确认历史匹配的核验方式。根据原始证据选择 1 标识符比对、2 多字段比对或 3 原始资料核对。证据不足时按回车退出，人工复核后再继续。脚本不会根据名称自动分类。使用非 root 用户时，先设置环境变量 DB_USER。

升级增加 source_record.verify_method 和 chk_source_evidence，刷新 6 个视图。MySQL DDL 会隐式提交，如中断请保持停写，核对错误并修正后可重跑。升级完成后双击 start.bat，选择 N。

## 录入、核验与查询

1. 在数据维护中录入规范实体和关系，建立数据源及其源记录。每条新源记录默认待核验。
2. 在「来源核验」选择对应实体，从来源中独立查找证据。只有同名信息时保留待核验，或选择「证据不足，保留未匹配」并填写原因。取得新证据后可以继续匹配。
   - **标识符比对**。填写来源中的 DOI、申请标识、ORCID 或 ROR，系统核对目标的对应标识。
   - **多字段比对**。选择两个不同的字段，分别填写原值。例如核对同名作者时，可以填写署名机构和发表论文题名。系统逐项查询该人员的关联记录，任一项缺失或不符都会拒绝保存。
   - **原始资料核对**。填写文件及页码、公告编号或网址等具体出处，再选择一个字段，填写原文中的值。系统比对该值，人工确认资料出处及内容。
   - 每个字段填一个值，日期按年、月、日填写。无法确认身份时请暂缓匹配。系统不会从外部资料中自动提取或推断缺失的信息。
3. Q1–Q5 要求成果至少有一条已核验并匹配的源记录。无来源的成果仍保留在数据维护和 Q6 中。页首论文和专利数按已溯源成果去重，人员和机构数按全部规范实体统计。
4. Q6 分别报告疑似重复和跨源收录。同标题的不同论文编号需人工复核。同一论文或专利编号关联多个来源属于正常跨源收录，按不同数据源计数并列出名称。

## SQL 独立运行

在不存在 tech6 的新环境中，用 MySQL Workbench 打开并执行 database.sql。文件中有 -- @section 标记，可在其后单独执行 Q1 至 Q6。首次执行为空结果是正常的。导入数据后可修改查询段中 @q（题名）、@topic（主题ID）、@src（来源ID）、@d1/@d2（日期）及 @clock（专利申请/公开日期）。0 代表不限ID，空字符串代表不限文字或日期。Q6 固定检查全库。

## 命令行启动

在项目根目录（PowerShell）执行：

    py -3 -m venv .venv
    .\.venv\Scripts\python.exe -m pip install -r requirements.txt
    .\.venv\Scripts\python.exe app.py --init
    .\.venv\Scripts\python.exe app.py

第二次使用不用执行 --init。app.py --init 默认只建立空库；已有 tech6 时会退出，不会覆盖数据库。密码由程序提示输入，不要提交进代码。

## 可选测试（独立空 MySQL 环境）

只有在不存在 tech6 的独立测试环境中，才运行：

    .\.venv\Scripts\python.exe app.py --init --demo
    .\.venv\Scripts\python.exe -m tests.verify
    .\.venv\Scripts\python.exe -m tests.verify_integrity
    .\.venv\Scripts\python.exe -m unittest -v tests.test_evidence

或先创建空库，然后在 Workbench 单独执行 tests/demo_data.sql（仅新建空库执行一次）。这些数据全部虚构，用于验证 Q1–Q6 和约束，不用于真实科研分析。验收测试只适用于原始模拟数据；DML 回滚，自增号可能产生空洞。

## 网上演示与本地系统的区别

GitHub Pages 可以发布根目录 index.html，浏览器只读演示六类查询，数据来自内置模拟快照。它不会连接或修改本地 MySQL。真正的数据库操作在本机 Flask 网页完成。不要将 MySQL 端口或这个未做身份权限分级的教学服务直接暴露到公网。

## 统计口径与设计

- 论文按发表日；专利按申请日或公开日，公开口径排除未知公开日。
- 成果按规范 ID 去重，科研人员按不同论文ID计数；合作按不同机构对及成果计数。
- 来源筛选先找出该来源收录的成果，详情及跨源关联保留全部出处。
- 原始来源与规范实体分离，核验与匹配状态区分，同名可疑记录只提示、不自动合并。
- 第三范式及完整性说明见 docs/database_integrity.md。测试结果见 docs/validation.txt。
