# 知源 | 第六组科技情报数据库

## 网页只读演示

下载后用浏览器打开 index.html，即可试用 Q1 至 Q6、组合筛选和成果详情，无须安装 MySQL。页面使用初始化样例快照，修改本地数据库不会同步到演示页。

仓库管理员可在 Settings → Pages → Deploy from a branch 选择 main 和 / (root)，保存后等待 GitHub 完成部署。预期地址为 https://umr127383636.github.io/database/ 。请勿在公开仓库保存密码、真实用户数据或私密报告。

## Windows 快速启动

1. 启动 MySQL 8.0.16 以上的 8.0 系列服务器，确认端口 3306，安装 Python 3.10+ 和 py 启动器。实测 MySQL 8.0.46。仅安装 Workbench 不含服务端。
2. 完整解压后双击 start.bat。首次联网安装依赖，输入数据库用户名（回车默认 root）。首次选 Y，按提示输入 MySQL 密码，输入时不回显。初始化和启动各连接一次，需分别输入。后续选 N。
3. 控制台出现 Running 后访问 http://127.0.0.1:5060/ 。关闭时按 Ctrl+C。数据保留在 MySQL 的 tech6 库。
4. 如需更换端口，在 PowerShell 中执行 $env:DB_PORT='3307' 后运行 .\start.bat。用户名也可用 DB_USER 设置。不要把密码写入代码。

## 命令行方式

在项目目录执行以下命令。没有 py 时可改用 python。
    
    py -3 -m venv .venv
    .\.venv\Scripts\python.exe -m pip install -r requirements.txt
    .\.venv\Scripts\python.exe app.py --init
    .\.venv\Scripts\python.exe verify.py
    .\.venv\Scripts\python.exe app.py

初始化只做一次。如需无样例空库，用 app.py --init --empty 代替第三步并跳过样例测试。已有 tech6 时初始化程序会退出，不覆盖原库。若初始化中断，DDL 已提交的部分不会自动回滚，先核查已有表。不要在已有同名库中强行续跑。单独导入时，使用支持 UTF-8 的 MySQL Workbench 依次完整执行 sql/01_schema.sql、02_demo.sql、03_views.sql。手工执行前确认不存在 tech6，遇错停止。手工导入成功后不再执行 --init。

## 操作与验收

- Q1 至 Q6 的脚本各自可在建好视图后独立执行。调整第三行变量即可。@topic、@src 是编号，0 表示不限。@q 是题名片段，@d1、@d2 为含边界的 YYYY-MM-DD，空字符串不限。@clock 取申请或公开。Q6 固定全库。
- 数据维护中选择表，点击查看表，再展开新增。先建数据源、论文等实体，记录编号后再添加作者、署名机构等。源记录先填来源编号和源内编号，再到来源核验页面人工选择同类型实体。无确切证据时可保持待核验，或写明原因并核验为未匹配。已核验记录的更正由管理员在事务中复核处理。
- verify.py 以初始样例为基准。已增改后请勿以该固定行数验收。约束测试均回滚，MySQL 自增编号可产生空洞。docs/tests.txt 为实测日志。docs/demo.mp4 是带字幕的系统页面演示，无音频。
- 本地教学版无业务登录和权限分级，勿对公网开放。初始化账号需有建库建表建视图及读写权限。运行时可使用只授予 tech6 的 SELECT、INSERT 及 source_record 的 UPDATE 的账号。测试另需 UPDATE 和 DELETE。建议保持严格 SQL 模式和外键检查。
- 1045 检查账号密码，2003 检查服务、主机及端口，1049 检查初始化。若 5060 被占用，可改 app.py 最后一行的端口。
- 全部样例均为虚构数据，示例标识、网址、机构及统计结果不代表真实科研事实。每次追加真实数据时应核实来源和领域范围。
