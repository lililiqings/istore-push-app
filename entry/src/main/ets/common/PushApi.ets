import { pushService } from '@kit.PushKit';
import { http } from '@kit.NetworkKit';
import { Ability } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const DOMAIN = 0x0000;
const TAG = 'PushApi';

/// 注册结果
export interface RegisterResult {
  ok: boolean;
  message: string;
}

/// 推送响应
export interface PushResponse {
  success: boolean;
  code: string;
  message: string;
}

/**
 * 推送业务层：只负责「取 Token / 上报 Token / 触发测试推送」，
 * 不碰任何 UI，页面调它即可。
 */
export class PushApi {
  // 进程内缓存的 Push Token
  private static token: string = '';

  /**
   * 向 Push Kit 申请 Token
   * 前提：AGC 已开通推送服务 + 应用签名与 AGC 中一致 + 真机（模拟器拿不到）
   */
  static async refreshToken(): Promise<string> {
    try {
      const token: string = await pushService.getToken();
      PushApi.token = token;
      hilog.info(DOMAIN, TAG, 'getToken ok, length=%{public}d', token.length);
      return token;
    } catch (err) {
      const e = err as BusinessError;
      hilog.error(DOMAIN, TAG, 'getToken failed: %{public}d %{public}s', e.code, e.message);
      // ArkTS 只允许 throw Error 类型，这里把错误码拼进消息里带出去
      throw new Error(`${e.code}: ${e.message}`);
    }
  }

  /// 取当前缓存 Token（为空说明还没取到）
  static getCachedToken(): string {
    return PushApi.token;
  }

  /**
   * 监听 Token 变化：卸载重装、恢复出厂、系统升级后 Token 会变，
   * 变了要立刻重新上报给服务端，否则老 Token 推不进来。
   * 注意：SDK 要求传一个 Ability 实例（传 EntryAbility 的 this 即可）
   */
  static onTokenUpdate(ability: Ability, callback: (token: string) => void): void {
    try {
      pushService.on('tokenUpdate', ability, (data: string) => {
        PushApi.token = data;
        callback(data);
      });
    } catch (err) {
      const e = err as BusinessError;
      hilog.error(DOMAIN, TAG, 'register tokenUpdate failed: %{public}d %{public}s', e.code, e.message);
    }
  }

  /**
   * 把 Token 上报到家里软路由上的推送服务
   * @param baseUrl 形如 http://192.168.1.1:8090（手机需与路由同一局域网）
   * @param apiKey  服务端配置的 X-Api-Key
   * @param alias   设备别名
   */
  static async register(baseUrl: string, apiKey: string, alias: string): Promise<RegisterResult> {
    if (PushApi.token.length === 0) {
      return { ok: false, message: '还没有拿到推送 Token，请确认应用已开通推送服务、签名与 AGC 包名一致' };
    }
    const url = PushApi.joinUrl(baseUrl, '/api/device/register');
    const body = JSON.stringify({ token: PushApi.token, alias: alias });
    const client = http.createHttp();
    try {
      const resp = await client.request(url, {
        method: http.RequestMethod.POST,
        header: PushApi.buildHeader(apiKey),
        extraData: body,
        connectTimeout: 8000,
        readTimeout: 8000,
        expectDataType: http.HttpDataType.STRING
      });
      if (resp.responseCode === 200) {
        return { ok: true, message: resp.result as string };
      }
      return { ok: false, message: `HTTP ${resp.responseCode}: ${resp.result as string}` };
    } catch (err) {
      const e = err as BusinessError;
      return { ok: false, message: `请求失败 ${e.code}: ${e.message}` };
    } finally {
      client.destroy();
    }
  }

  /// 触发一条测试推送（让服务端走一遍华为接口）
  static async sendTest(baseUrl: string, apiKey: string, title: string, body: string): Promise<PushResponse> {
    const url = PushApi.joinUrl(baseUrl, '/api/push');
    const client = http.createHttp();
    try {
      const resp = await client.request(url, {
        method: http.RequestMethod.POST,
        header: PushApi.buildHeader(apiKey),
        extraData: JSON.stringify({ title: title, body: body }),
        connectTimeout: 8000,
        readTimeout: 15000,
        expectDataType: http.HttpDataType.STRING
      });
      const text = resp.result as string;
      if (resp.responseCode !== 200) {
        return { success: false, code: `HTTP_${resp.responseCode}`, message: text };
      }
      const obj = JSON.parse(text) as PushResponse;
      return obj;
    } catch (err) {
      const e = err as BusinessError;
      return { success: false, code: 'CLIENT_ERROR', message: `${e.code}: ${e.message}` };
    } finally {
      client.destroy();
    }
  }

  // ---------------- 内部工具 ----------------

  /// 去掉末尾斜杠后拼接路径
  private static joinUrl(baseUrl: string, path: string): string {
    let base = baseUrl.trim();
    while (base.length > 0 && base.endsWith('/')) {
      base = base.substring(0, base.length - 1);
    }
    return base + path;
  }

  /// 统一构造请求头
  private static buildHeader(apiKey: string): Record<string, string> {
    const header: Record<string, string> = {
      'Content-Type': 'application/json'
    };
    if (apiKey.length > 0) {
      header['X-Api-Key'] = apiKey;
    }
    return header;
  }
}
