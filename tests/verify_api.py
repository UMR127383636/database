"""在独立的原始演示库中运行 python -m tests.verify_api。仅执行读取。"""
import getpass
import os
from app import API_TOKEN, PAGES_ORIGIN, app

if "DB_PASSWORD" not in os.environ:
    os.environ["DB_PASSWORD"] = getpass.getpass("MySQL password: ")

client = app.test_client()
headers = {"Origin": PAGES_ORIGIN, "Authorization": "Bearer " + API_TOKEN}
path = "/api/query/1"
pre = client.options(path, headers={"Origin": PAGES_ORIGIN,
                                    "Access-Control-Request-Headers": "authorization",
                                    "Access-Control-Request-Method": "GET"})
assert pre.status_code == 204
assert pre.headers["Access-Control-Allow-Origin"] == PAGES_ORIGIN
assert client.get(path).status_code == 401
assert client.get(path, headers={**headers, "Origin": "https://other.invalid"}).status_code == 403
assert client.post(path, headers=headers).status_code == 405
assert client.get(path + "?d1=2025-12-01&d2=2024-01-01", headers=headers).status_code == 400
assert client.get("/api/query/7", headers=headers).status_code == 404
for n, count in enumerate([10, 4, 5, 5, 39, 13], 1):
    response = client.get(f"/api/query/{n}", headers=headers)
    assert response.status_code == 200 and response.headers["Cache-Control"] == "no-store"
    result = response.get_json()
    assert result["query"] == n and result["count"] == len(result["rows"]) == count
    assert result["stats"]["数据源"] == len(result["sources"]) == 3
    if n == 1:
        for row in result["rows"]:
            url = f"/api/detail/{row['类别']}/{row['编号']}"
            assert client.get(url).status_code == 401
            detail = client.get(url, headers=headers).get_json()
            assert detail["title"] == row["成果名称"] and detail["info"]["来源追溯"]
params = dict(q="检索", topic=1, src=2, d1="2023-01-01", d2="2023-12-31")
filtered = client.get(path, query_string=params, headers=headers).get_json()
assert filtered["count"] == 1 and filtered["rows"][0]["发表或申请日"] == "2023-05-01"
print("接口权限、六类查询、10 项详情及组合筛选均通过")
