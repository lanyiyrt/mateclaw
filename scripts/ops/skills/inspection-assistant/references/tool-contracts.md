# v3.1四工具契约

所有user_id都是业务账号，例如y00588523；本期由Skill显式传入，不使用登录JWT映射。MCP连接的服务Token由连接配置携带，Skill不填写。

| 工具 | 必填 | 可选 |
|---|---|---|
| start_inspection | user_id、inspection_items答案数组、recipient_emails完整邮箱数组 | 无 |
| create_inspection_schedule | 同上，加cron_expression | 无 |
| get_inspection_task | user_id、task_id | wait_seconds=0或15，默认0 |
| list_inspection_tasks | user_id | cursor、page_size，最大100 |

创建示例：{"user_id":"y00588523","inspection_items":["SUBDB数据库"],"recipient_emails":["xx@gmail.com","yyy@gmail.com"]}。

创建code=OK、status=CREATED只表示已创建。SUBMIT_UNKNOWN保留原账号/ID先核查；不自动重建。查询execution_state/terminal描述执行结果，has_result=true可包含空异常列表。无报告或投递字段时不推断。

四工具不接收request_id/catalog_version/schedule_spec、任意SQL、知识库路径和脚本参数。不调用已移除的目录、独立报告或模拟触发工具。工具名称以前台实际可见/搜索发现的名称为准。
