# 知源｜生成式人工智能科技情报数据库（第六组）

围绕老师规定的业务规则、边界条件及 Q1–Q6，使用 MySQL + Flask + HTML 实现本地数据库系统。正式初始化**默认为空库**，不推断缺失数据、不仅凭同名合并实体。

## 项目文件

| 文件 | 用途 |
| --- | --- |
| database.sql | 唯一的正式 SQL 文件：建库、20 张基本表、完整性约束、6 个视图及 Q1–Q6 |
| app.py | Flask 后端：网页路由、参数接收、维护与核验 |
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
4. 启动后浏览器打开 http://127.0.0.1:5060/ 。关闭时按 Ctrl+C。
5. 空库会显示暂无记录。可以先在 Workbench 插入真实数据，或通过数据维护界面录入实体、关系和来源。核验操作要求提供依据；不确定实体可保留未核验或已核验未匹配。

如果已经用之前的脚本创建 tech6 并且仅有20张表，请先备份，再在 Workbench 单独执行 database.sql 中的 03_views.sql 段创建6个视图，然后启动选择 N。不要重复执行整个建库部分。数据库中已有数据不会因更新项目代码而被删除。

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

或先创建空库，然后在 Workbench 单独执行 tests/demo_data.sql（仅新建空库执行一次）。这些数据全部虚构，用于验证 Q1–Q6 和约束，不用于真实科研分析。验收测试只适用于原始模拟数据；DML 回滚，自增号可能产生空洞。

## 网上演示与本地系统的区别

GitHub Pages 可以发布根目录 index.html，浏览器只读演示六类查询，数据来自内置模拟快照。它不会连接或修改本地 MySQL。真正的数据库操作在本机 Flask 网页完成。不要将 MySQL 端口或这个未做身份权限分级的教学服务直接暴露到公网。

## 统计口径与设计

- 论文按发表日；专利按申请日或公开日，公开口径排除未知公开日。
- 成果按规范 ID 去重，科研人员按不同论文ID计数；合作按不同机构对及成果计数。
- 来源筛选先找出该来源收录的成果，详情及跨源关联保留全部出处。
- 原始来源与规范实体分离，核验与匹配状态区分，同名可疑记录只提示、不自动合并。
- 第三范式及完整性说明见 docs/database_integrity.md。测试结果见 docs/validation.txt。
