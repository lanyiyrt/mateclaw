# 新服务器：只部署代码与巡检Skill

本方案不迁移旧用户、模型配置、员工、知识库、MCP连接、数据库、登录密钥或上传资料。MateClaw平台Java/前端业务源码保持官方3.1.0；保留巡检Skill及编译/启动辅助脚本。到新服务器重新配置全部业务资料。

本机上次复制进新目录的data、.env.local和logs已移出到迁移备份区，两个后台实例已停止。旧目录和备份未删除。新目录当前不包含这些旧运行状态。

## 1. 构建环境与产物

本次验证环境：JDK21、Maven3.9.11、Node24.11.0、pnpm9.4.0。源码构建需要这些工具；新服务器只运行已编译JAR时需要JDK21。

先确认java、mvn、node及corepack在PATH中。Windows没有mvn.cmd时，把你安装的Maven的bin目录加入当前终端PATH；不要依赖旧MateClaw项目target中的本机工具目录。

| 产物 | 编译后位置 |
|---|---|
| MateClaw3.1，包含前端 | mateclaw-server/target/mateclaw-server-3.1.0.jar |
| 巡检Skill，8个文件 | mateclaw-server/target/inspection-assistant.zip |
| 独立巡检MCP | 相邻ops-mcp-tool/target/inspection-standalone/ops-inspection-mcp.jar |

独立MCP包只包含巡检相关入口/工具及公开模板，不打包原工程application.yaml、其他业务MCP类或本地数据。MCP业务仍为四工具，Skill在MateClaw中读取知识库。

## 2. Windows PowerShell编译

### MateClaw与Skill

```powershell
Set-Location 'D:\project\ops-assistant\mateclaw\mateclaw-ui'
corepack.cmd pnpm install --frozen-lockfile
corepack.cmd pnpm build

Set-Location 'D:\project\ops-assistant\mateclaw'
mvn.cmd -pl mateclaw-server -am clean package -DskipTests
.\scripts\ops\package-inspection-skill.ps1
```

必须先构建前端再打包后端，才能把新前端放入JAR；Skill最后打包，避免mvn clean删除ZIP。

### 独立巡检MCP

```powershell
Set-Location 'D:\project\ops-assistant\ops-mcp-tool'
mvn.cmd -Pinspection-standalone clean package -DskipTests
```

使用inspection-standalone构建配置。旧的全工程默认包用于原工程其他服务，不作为本次新服务器的巡检部署包。重编译前先停止正在使用相应JAR的实例。

## 3. Windows新环境启动

以下示例假设在新服务器按相同源码目录布局部署。目录不同时替换Set-Location路径。

### MateClaw：首次创建新登录密钥，再启动

```powershell
Set-Location 'D:\project\ops-assistant\mateclaw'
if (!(Test-Path -LiteralPath '.env.local')) {
    $newSecret = [Guid]::NewGuid().ToString('N') + [Guid]::NewGuid().ToString('N')
    [IO.File]::WriteAllText(
        (Join-Path (Get-Location) '.env.local'),
        ('JWT_SECRET=' + $newSecret + [Environment]::NewLine),
        [Text.UTF8Encoding]::new($false))
}
.\scripts\ops\start-inspection-mateclaw.ps1 -ListenAddress '0.0.0.0'
```

只在新环境首次生成密钥，后续重启保留该文件。它是新服务器配置，不从旧环境复制，不提交Git。脚本也支持直接使用JWT_SECRET环境变量。

默认在新工作目录下创建全新H2及工作空间；需要MySQL等外部配置时，按MateClaw官方配置设置环境变量，或用`-Config C:\config\mateclaw.properties`加载外部配置。脚本不再强制使用迁移数据库，也不读取MCP身份配置。

访问`http://服务器IP:18088/`，使用全新实例的初始化账号登录，重新配置模型、员工、两个知识库和MCP连接。官方初始化生成的默认项属于新实例，不是旧数据迁移。

### MCP：先用全新Mock配置跑通

在另一个PowerShell窗口：

```powershell
Set-Location 'D:\project\ops-assistant\ops-mcp-tool'
.\scripts\inspection\initialize-mock.ps1
.\scripts\inspection\run-mock.ps1 -ListenAddress '0.0.0.0'
```

initialize-mock只在新服务器首次生成mcp.properties和connection.json；不生成业务用户、Excel或签名映射。已有本机测试目录不要复制到服务器；服务重启直接run-mock，无需重新初始化。

监听18090。MateClaw连接URL为`http://MCP服务器IP:18090/mcp/inspection`，Streamable HTTP；Authorization填写新生成connection.json中的实际值。连接名ops-inspection，读取超时至少60秒，刷新后恰好四工具。

### MCP：使用外部配置启动独立服务

当需要指定配置或切换真实后端时：

```powershell
Set-Location 'D:\project\ops-assistant\ops-mcp-tool'
# 先在服务器创建config/inspection.properties，设置服务Token及模式。
# Mock参考src/main/resources/inspection/mock-standalone.properties.example。
# 真实模式参考src/main/resources/inspection/live-v31.properties.example。
java -jar .\target\inspection-standalone\ops-inspection-mcp.jar `
  --spring.config.additional-location=file:./config/inspection.properties `
  --server.address=0.0.0.0 --server.port=18090
```

MOCK不真实采集、调度或发信。LIVE需要重新填写已核实的原HTTP接口、GaussDB连接、cron方言、多邮箱字段和业务状态映射，不自动建生产表。Mock启动脚本只允许MOCK，切LIVE使用上述独立入口。

## 4. Linux源码编译

示例把两个代码仓放在/opt/ops-assistant，路径按实际部署调整：

```bash
cd /opt/ops-assistant/mateclaw/mateclaw-ui
corepack pnpm install --frozen-lockfile
corepack pnpm build

cd /opt/ops-assistant/mateclaw
mvn -pl mateclaw-server -am clean package -DskipTests

# 将Skill本体及references放在ZIP根目录；需要python3。
python3 - <<'PY'
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED
root = Path('scripts/ops/skills/inspection-assistant')
target = Path('mateclaw-server/target/inspection-assistant.zip')
target.parent.mkdir(parents=True, exist_ok=True)
with ZipFile(target, 'w', ZIP_DEFLATED) as z:
    for p in sorted(root.rglob('*')):
        if p.is_file():
            z.write(p, p.relative_to(root).as_posix())
print(target)
PY

cd /opt/ops-assistant/ops-mcp-tool
mvn -Pinspection-standalone clean package -DskipTests
```

## 5. Linux新环境启动

### MateClaw

```bash
cd /opt/ops-assistant/mateclaw
umask 077
if [ ! -f .env.local ]; then
  printf 'JWT_SECRET=%s\n' "$(openssl rand -hex 48)" > .env.local
fi
set -a
. ./.env.local
set +a
java -jar mateclaw-server/target/mateclaw-server-3.1.0.jar \
  --server.address=0.0.0.0 --server.port=18088
```

### MCP（全新Mock示例）

新终端执行：

```bash
cd /opt/ops-assistant/ops-mcp-tool
mkdir -p config
if [ ! -f config/inspection.properties ]; then
  cp src/main/resources/inspection/mock-standalone.properties.example config/inspection.properties
fi
umask 077
if [ ! -f .env.local ]; then
  printf 'OPS_INSPECTION_SERVICE_TOKEN=%s\n' "$(openssl rand -hex 32)" > .env.local
fi
set -a
. ./.env.local
set +a
java -jar target/inspection-standalone/ops-inspection-mcp.jar \
  --spring.config.additional-location=file:./config/inspection.properties \
  --server.address=0.0.0.0 --server.port=18090
```

MCP新配置通过环境变量读取服务Token。MateClaw请求头填写该Token的实际值。两个实例的.env.local分别维护，JWT_SECRET与MCP服务Token不是同一个用途。

以上以前台方式启动，生产常驻可交给服务器现有服务管理方式。两个服务各用自己的工作目录，H2文件互不共用。

## 6. 只上传构建产物时

新服务器无需Maven/Node，上传两个新JAR、Skill ZIP以及所需公开配置模板即可。工作目录例如：

```text
/opt/mateclaw/               MateClaw JAR、Skill ZIP，新服务器自行生成.env.local/data
/opt/inspection-mcp/         独立MCP JAR，新服务器自行创建inspection.properties、密钥和data
```

启动时把上文java -jar后的路径改为实际JAR文件名即可。不要上传旧data、.env.local、logs、migration-backups、历史部署JAR或原工程本地application.yaml。两个JAR不包含旧数据库和用户配置；独立MCP包也不包含原工程其他服务配置。

## 7. 新服务器配置与验证顺序

1. 启动MateClaw并登录，重新配置模型、巡检员工。
2. 创建/导入智能运维-用户信息和智能运维-巡检模块，确保页面保留完整账号/全部邮箱和完整模块清单。
3. 启动新MCP，添加新连接和新服务Token，确认只有四工具。
4. 导入inspection-assistant.zip，绑定两个Wiki知识库、Wiki只读工具和四业务MCP。
5. 输入工号后验证模块答案和双邮箱透传；立即创建后15秒一次、最多6次；普通查询只查一次。

MCP不配置MateClaw用户映射、知识库ID或Wiki读取凭据。新环境里的业务用户工号、邮箱、模块、模型和后端连接全部由你重新配置。
