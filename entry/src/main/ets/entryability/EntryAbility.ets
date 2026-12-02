import { AbilityConstant, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';
import { PushApi } from '../common/PushApi';

const DOMAIN = 0x0000;

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    this.context.getApplicationContext().setColorMode(ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);

    // 应用启动就取一次 Push Token：华为建议每次启动都取，Token 变了要及时更新服务端
    PushApi.refreshToken()
      .then((token: string) => {
        AppStorage.setOrCreate<string>('pushToken', token);
        hilog.info(DOMAIN, 'EntryAbility', 'push token ready');
      })
      .catch(() => {
        hilog.warn(DOMAIN, 'EntryAbility', 'push token not ready, check AGC config / signing');
      });

    // 监听 Token 变化（重装、恢复出厂、换区都会触发）
    PushApi.onTokenUpdate(this, (token: string) => {
      AppStorage.setOrCreate<string>('pushToken', token);
      hilog.info(DOMAIN, 'EntryAbility', 'push token updated');
    });
  }

  onDestroy(): void {
    hilog.info(DOMAIN, 'EntryAbility', '%{public}s', 'Ability onDestroy');
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    windowStage.loadContent('pages/Index', (err) => {
      if (err.code) {
        hilog.error(DOMAIN, 'EntryAbility', 'Failed to load content: %{public}s', JSON.stringify(err));
        return;
      }
      hilog.info(DOMAIN, 'EntryAbility', 'Succeeded in loading the content.');
    });
  }

  onWindowStageDestroy(): void {
    hilog.info(DOMAIN, 'EntryAbility', '%{public}s', 'Ability onWindowStageDestroy');
  }

  onForeground(): void {
    hilog.info(DOMAIN, 'EntryAbility', '%{public}s', 'Ability onForeground');
  }

  onBackground(): void {
    hilog.info(DOMAIN, 'EntryAbility', '%{public}s', 'Ability onBackground');
  }
}
