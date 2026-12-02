# istore推送 · 鸿蒙客户端

iStoreOS 软路由推送服务的鸿蒙接收端：把家里软路由的事件（来电、NAS 告警、脚本）直接收进系统通知栏。

推送走华为 Push Kit V3，服务端跑在路由自己的 docker 里，**不经任何第三方推送平台**。服务端与 LuCI 插件在本仓库的姊妹项目 [`istore-push`](https://github.com/lililiqings/istore-push)。

- 应用名：**istore推送**
- 包名：`io.github.lililiqings.istorepush`
- 版本：1.0.0（versionCode 1000000）
- 形态：单 HAP，`entry` 模块，仅申请 `ohos.permission.INTERNET`

## 客户端只填两样东西

装好打开就是首屏，全部配置只有两项：

| 输入 | 填什么 | 例子 |
| --- | --- | --- |
| 推送地址 | 路由上推送服务的地址 | `http://192.168.1.1:8090` |
| 调用口令 | LuCI 插件里那个 `api_key` | `k3f9m2q7x1v8b4n6` |

其余全自动：设备别名取自系统机型名，Push Token 启动时向华为申请，点「保存并注册」后把 Token 交给服务端，配置存在本机 preferences，下次打开自动带出并重新注册。首屏底部会显示「已连接 / 未连接」，连上就说明路由侧的 `/health` 里 `deviceCount ≥ 1`。

推送地址可以只写 `192.168.1.1:8090`，程序会自动补 `http://` 并去掉结尾斜杠。

## 编译

用 DevEco Studio（API 12 及以上）直接打开本目录，或者命令行：

```powershell
$env:DEVECO_SDK_HOME = 'D:\Program Files\Huawei\DevEco Studio\sdk'
$env:JAVA_HOME = 'D:\Program Files\Huawei\DevEco Studio\jbr'
$env:Path = "C:\Windows\System32;D:\Program Files\Huawei\DevEco Studio\tools\node;D:\Program Files\Huawei\DevEco Studio\tools\ohpm\bin;D:\Program Files\Huawei\DevEco Studio\jbr\bin;$env:Path"
node "D:\Program Files\Huawei\DevEco Studio\tools\hvigor\bin\hvigorw.js" --mode module -p product=default -p module=entry@default assembleHap --no-daemon
```

产物：`entry\build\default\outputs\default\entry-default-unsigned.hap`。

未配置签名时只会出 unsigned HAP，装机需要自己在 DevEco 里配证书，或者用 `hdc install` 装已签名的包。

## 包名与 AGC

Push Token 是华为按「应用身份」签发的，所以包名必须与 AppGallery Connect 里的应用**完全一致**：

1. 在 [AppGallery Connect](https://developer.huawei.com/consumer/cn/service/josp/agc/index.html) 建项目、建应用，包名填 `io.github.lililiqings.istorepush`；
2. 打开 **推送服务（Push Kit）**，协议选 V3；
3. 用同一个项目下的服务账号密钥去配路由侧插件（三样值：项目 ID / 密钥 ID / 服务账号 ID，详见姊妹仓库 README）。

包名对不上时，`getToken` 会报 `1000900010`（应用身份非法）。

## 目录结构

```
AppScope/                 应用级配置（bundleName、图标、应用名）
entry/src/main/
  ets/pages/Index.ets     首屏：地址 + 口令 + 状态
  ets/common/PushApi.ets  注册与健康检查的 HTTP 封装
  ets/common/ConfigStore.ets  本机配置读写（preferences）
  ets/entryability/       Ability 入口
  module.json5            模块与权限声明
  resources/              图标、字符串、页面路由
PRIVACY.md                隐私说明
```

## 隐私

本应用不采集、不上传任何用户数据，只做两件事：向华为申请本机 Push Token，以及把它连同设备别名 POST 到你填的那台路由。没有埋点、没有统计、没有第三方 SDK（除系统 Push Kit）。详见 [PRIVACY.md](PRIVACY.md)。

## 许可

MIT
