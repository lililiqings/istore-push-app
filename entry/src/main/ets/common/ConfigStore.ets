import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';

/// 客户端只存两样东西：路由推送地址 + 调用口令
export interface AppConfig {
  serverUrl: string;
  apiKey: string;
}

const STORE_NAME = 'istorepush_settings';

/**
 * 配置存取：把用户填的地址与口令存进本机 preferences，
 * 下次打开自动带出来，不用重复填。
 */
export class ConfigStore {
  private static store: preferences.Preferences | undefined = undefined;

  private static async open(ctx: common.Context): Promise<preferences.Preferences> {
    if (ConfigStore.store === undefined) {
      ConfigStore.store = await preferences.getPreferences(ctx, STORE_NAME);
    }
    return ConfigStore.store;
  }

  static async load(ctx: common.Context): Promise<AppConfig> {
    try {
      const p = await ConfigStore.open(ctx);
      const url = await p.get('serverUrl', '');
      const key = await p.get('apiKey', '');
      return { serverUrl: url as string, apiKey: key as string };
    } catch (err) {
      return { serverUrl: '', apiKey: '' };
    }
  }

  static async save(ctx: common.Context, cfg: AppConfig): Promise<void> {
    const p = await ConfigStore.open(ctx);
    await p.put('serverUrl', cfg.serverUrl);
    await p.put('apiKey', cfg.apiKey);
    await p.flush();
  }
}
