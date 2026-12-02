import { common } from '@kit.AbilityKit';
import { deviceInfo } from '@kit.BasicServicesKit';
import { notificationManager } from '@kit.NotificationKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { PushApi, RegisterResult, PushResponse } from '../common/PushApi';
import { ConfigStore, AppConfig } from '../common/ConfigStore';

@Entry
@Component
struct Index {
  // ---- 只放界面展示需要的数据，网络与存储都在 PushApi / ConfigStore 里 ----
  @State serverUrl: string = '';
  @State apiKey: string = '';
  @State connected: boolean = false;
  @State busy: boolean = false;
  @State logText: string = '填写路由地址与调用口令，保存后会注册这台手机';
  private alias: string = '我的手机';

  aboutToAppear(): void {
    this.alias = Index.deviceAlias();
    this.init();
  }

  /// 设备别名：优先用系统机型名，取不到就用默认值
  private static deviceAlias(): string {
    const name: string = deviceInfo.marketName;
    if (name !== undefined && name.length > 0) {
      return name;
    }
    return '我的手机';
  }

  private async init(): Promise<void> {
    const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
    const cfg: AppConfig = await ConfigStore.load(ctx);
    this.serverUrl = cfg.serverUrl;
    this.apiKey = cfg.apiKey;
    // 之前配过就直接注册一次，打开即用
    if (cfg.serverUrl.length > 0 && cfg.apiKey.length > 0) {
      await this.doRegister();
    }
  }

  build() {
    Scroll() {
      Column({ space: 14 }) {
        Text('istore推送')
          .fontSize(26)
          .fontWeight(FontWeight.Bold)
          .width('100%')
        Text('把 iStoreOS 的来电与告警，通过华为系统通道推到这台手机')
          .fontSize(13)
          .fontColor('#8A8A8E')
          .width('100%')

        // ---------- 连接设置 ----------
        Column({ space: 12 }) {
          Text('连接设置')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .width('100%')
          TextInput({ text: this.serverUrl, placeholder: '推送地址，例如 http://192.168.1.1:8090' })
            .width('100%')
            .type(InputType.URL)
            .enabled(!this.busy)
            .onChange((v: string) => {
              this.serverUrl = v;
            })
          TextInput({ text: this.apiKey, placeholder: '调用口令（X-Api-Key）' })
            .width('100%')
            .type(InputType.Password)
            .enabled(!this.busy)
            .onChange((v: string) => {
              this.apiKey = v;
            })
          Text('地址和口令都在 LuCI「服务 → 鸿蒙推送服务」里，口令与本机一致即可')
            .fontSize(11)
            .fontColor('#8A8A8E')
            .width('100%')

          Button(this.busy ? '处理中…' : '保存并注册')
            .width('100%')
            .enabled(!this.busy)
            .onClick(() => {
              this.doSaveAndRegister();
            })
        }
        .padding(16)
        .backgroundColor('#FFFFFF')
        .borderRadius(16)
        .width('100%')

        // ---------- 状态 ----------
        Row({ space: 8 }) {
          Circle({ width: 8, height: 8 })
            .fill(this.connected ? '#34C759' : '#C7C7CC')
          Text(this.connected ? '已连接：这台手机会收到路由推送' : '未连接：先完成上面的设置')
            .fontSize(13)
            .fontColor(this.connected ? '#34C759' : '#8A8A8E')
            .layoutWeight(1)
        }
        .padding(14)
        .backgroundColor('#FFFFFF')
        .borderRadius(14)
        .width('100%')

        // ---------- 权限与测试 ----------
        Column({ space: 10 }) {
          Text('权限与测试')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .width('100%')
          Row({ space: 10 }) {
            Button('开启通知权限')
              .layoutWeight(1)
              .backgroundColor('#EEF3FF')
              .fontColor('#0A59F7')
              .enabled(!this.busy)
              .onClick(() => {
                this.doEnableNotification();
              })
            Button('发送测试')
              .layoutWeight(1)
              .enabled(!this.busy)
              .onClick(() => {
                this.doSendTest();
              })
          }
          .width('100%')
        }
        .padding(16)
        .backgroundColor('#FFFFFF')
        .borderRadius(16)
        .width('100%')

        Text(this.logText)
          .fontSize(12)
          .fontColor('#5B6B5A')
          .padding(12)
          .backgroundColor('#F2F7F2')
          .borderRadius(12)
          .width('100%')

        Text('本应用不收集任何信息：地址与口令只存在本机，请求只发往你填写的地址。')
          .fontSize(11)
          .fontColor('#A0A0A5')
          .width('100%')
      }
      .padding(20)
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F5F6F8')
  }


  /// 轻提示：用 UIContext 的新接口，避免 promptAction 静态方法弃用告警
  private toast(msg: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: msg });
    } catch (err) {
      // 提示失败不影响主流程
    }
  }
  // ================= 业务动作 =================

  /// 去掉首尾空白、补协议、去掉末尾斜杠；返回空串表示不合法
  private normalizeUrl(raw: string): string {
    let v: string = raw.trim();
    if (v.length === 0) {
      return '';
    }
    if (!v.startsWith('http://') && !v.startsWith('https://')) {
      v = 'http://' + v;
    }
    while (v.endsWith('/')) {
      v = v.substring(0, v.length - 1);
    }
    return v;
  }

  private async doSaveAndRegister(): Promise<void> {
    const url = this.normalizeUrl(this.serverUrl);
    if (url.length === 0) {
      this.toast('请填写推送地址');
      return;
    }
    if (this.apiKey.trim().length === 0) {
      this.toast('请填写调用口令');
      return;
    }
    this.serverUrl = url;
    this.apiKey = this.apiKey.trim();
    this.busy = true;
    const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
    await ConfigStore.save(ctx, { serverUrl: this.serverUrl, apiKey: this.apiKey });
    await this.doRegister();
    this.busy = false;
  }

  private async doRegister(): Promise<void> {
    this.logText = '正在注册这台手机…';
    try {
      if (PushApi.getCachedToken().length === 0) {
        this.logText = '正在向系统申请推送 Token…';
        await PushApi.refreshToken();
      }
      const result: RegisterResult = await PushApi.register(this.serverUrl, this.apiKey, this.alias);
      this.connected = result.ok;
      this.logText = result.ok ? `注册成功：${result.message}` : `注册失败：${result.message}`;
    } catch (err) {
      const e = err as Error;
      this.connected = false;
      this.logText = `注册失败：${e.message}（检查签名与 AGC 包名是否一致）`;
    }
  }

  private async doEnableNotification(): Promise<void> {
    try {
      const enabled = await notificationManager.isNotificationEnabled();
      if (enabled) {
        this.logText = '通知权限已开启';
        return;
      }
      const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext;
      await notificationManager.requestEnableNotification(ctx);
      this.logText = '已弹出授权框，请点「允许」';
    } catch (err) {
      const e = err as BusinessError;
      this.logText = `申请通知权限失败 ${e.code}: ${e.message}`;
    }
  }

  private async doSendTest(): Promise<void> {
    if (!this.connected) {
      this.toast('先保存并注册');
      return;
    }
    this.busy = true;
    this.logText = '正在让路由发一条测试通知…';
    const resp: PushResponse = await PushApi.sendTest(this.serverUrl, this.apiKey, '测试通知', '来自 iStoreOS 的推送');
    this.logText = resp.success ? `推送成功，code=${resp.code}` : `推送失败 ${resp.code}: ${resp.message}`;
    this.busy = false;
  }
}
