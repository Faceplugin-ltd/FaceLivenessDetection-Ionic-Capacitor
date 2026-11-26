import { WebPlugin } from '@capacitor/core';

import type {
  ActiveLivenessOptions,
  ActiveLivenessResult,
  FaceLivenessSdkPlugin,
  LicenseStatus,
} from './definitions';

/**
 * Web fallback.
 *
 * Liveness runs in the native engine and on the native screens, so there is nothing to do in a
 * browser. Every call rejects with a clear message rather than returning a fake verdict — an
 * anti-spoofing check that quietly passes would be worse than no check at all.
 */
export class FaceLivenessSdkWeb extends WebPlugin implements FaceLivenessSdkPlugin {
  /** `WebPlugin.unavailable` builds the CapacitorException Capacitor expects here. */
  private notOnWeb(method: string): never {
    throw this.unavailable(
      `FaceLivenessSdk.${method}() is only available on Android and iOS: the engine and both ` +
        `liveness screens are native.`,
    );
  }

  async start(): Promise<{ code: number }> {
    this.notOnWeb('start');
  }

  async licenseStatus(): Promise<LicenseStatus> {
    this.notOnWeb('licenseStatus');
  }

  async lastLicenseError(): Promise<{ message: string }> {
    this.notOnWeb('lastLicenseError');
  }

  async machineCode(): Promise<{ code: string }> {
    this.notOnWeb('machineCode');
  }

  async startActiveLiveness(
    _options: ActiveLivenessOptions,
  ): Promise<{ result?: ActiveLivenessResult }> {
    this.notOnWeb('startActiveLiveness');
  }

  async startPassiveLiveness(): Promise<void> {
    this.notOnWeb('startPassiveLiveness');
  }
}
