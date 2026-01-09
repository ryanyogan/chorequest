// Push Notification Manager for ChoreQuest

const CSRF_TOKEN = () => document.querySelector("meta[name='csrf-token']")?.getAttribute("content");

class PushNotifications {
  constructor() {
    this.vapidPublicKey = null;
    this.subscription = null;
    this.swRegistration = null;
  }

  async init() {
    // Check if push notifications are supported
    if (!('serviceWorker' in navigator) || !('PushManager' in window)) {
      console.log('Push notifications not supported');
      return false;
    }

    try {
      // Register service worker
      this.swRegistration = await navigator.serviceWorker.register('/sw.js');
      console.log('Service Worker registered');

      // Get VAPID public key
      const response = await fetch('/api/push/vapid-key');
      if (!response.ok) {
        console.log('Push notifications not configured on server');
        return false;
      }

      const data = await response.json();
      this.vapidPublicKey = data.vapid_public_key;

      // Check existing subscription
      this.subscription = await this.swRegistration.pushManager.getSubscription();

      return true;
    } catch (error) {
      console.error('Failed to initialize push notifications:', error);
      return false;
    }
  }

  // Convert VAPID key from base64 to Uint8Array
  urlBase64ToUint8Array(base64String) {
    const padding = '='.repeat((4 - base64String.length % 4) % 4);
    const base64 = (base64String + padding)
      .replace(/-/g, '+')
      .replace(/_/g, '/');

    const rawData = window.atob(base64);
    const outputArray = new Uint8Array(rawData.length);

    for (let i = 0; i < rawData.length; ++i) {
      outputArray[i] = rawData.charCodeAt(i);
    }
    return outputArray;
  }

  async subscribe() {
    if (!this.swRegistration || !this.vapidPublicKey) {
      throw new Error('Push notifications not initialized');
    }

    try {
      // Request notification permission
      const permission = await Notification.requestPermission();
      if (permission !== 'granted') {
        throw new Error('Notification permission denied');
      }

      // Subscribe to push service
      const subscription = await this.swRegistration.pushManager.subscribe({
        userVisibleOnly: true,
        applicationServerKey: this.urlBase64ToUint8Array(this.vapidPublicKey)
      });

      // Send subscription to server
      const response = await fetch('/api/push/subscribe', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'X-CSRF-Token': CSRF_TOKEN()
        },
        body: JSON.stringify({
          subscription: {
            endpoint: subscription.endpoint,
            keys: {
              p256dh: this.arrayBufferToBase64(subscription.getKey('p256dh')),
              auth: this.arrayBufferToBase64(subscription.getKey('auth'))
            },
            device_name: this.getDeviceName()
          }
        })
      });

      if (!response.ok) {
        throw new Error('Failed to save subscription on server');
      }

      this.subscription = subscription;
      console.log('Push notification subscription successful');
      return true;
    } catch (error) {
      console.error('Failed to subscribe:', error);
      throw error;
    }
  }

  async unsubscribe() {
    if (!this.subscription) {
      return true;
    }

    try {
      // Unsubscribe from push service
      await this.subscription.unsubscribe();

      // Remove subscription from server
      await fetch('/api/push/unsubscribe', {
        method: 'DELETE',
        headers: {
          'Content-Type': 'application/json',
          'X-CSRF-Token': CSRF_TOKEN()
        },
        body: JSON.stringify({
          endpoint: this.subscription.endpoint
        })
      });

      this.subscription = null;
      console.log('Push notification unsubscription successful');
      return true;
    } catch (error) {
      console.error('Failed to unsubscribe:', error);
      throw error;
    }
  }

  isSubscribed() {
    return this.subscription !== null;
  }

  isSupported() {
    return 'serviceWorker' in navigator && 'PushManager' in window;
  }

  getPermissionState() {
    if (!('Notification' in window)) {
      return 'unsupported';
    }
    return Notification.permission;
  }

  arrayBufferToBase64(buffer) {
    const bytes = new Uint8Array(buffer);
    let binary = '';
    for (let i = 0; i < bytes.byteLength; i++) {
      binary += String.fromCharCode(bytes[i]);
    }
    return window.btoa(binary);
  }

  getDeviceName() {
    const ua = navigator.userAgent;
    if (/iPhone/i.test(ua)) return 'iPhone';
    if (/iPad/i.test(ua)) return 'iPad';
    if (/Android/i.test(ua)) return 'Android';
    if (/Mac/i.test(ua)) return 'Mac';
    if (/Windows/i.test(ua)) return 'Windows';
    if (/Linux/i.test(ua)) return 'Linux';
    return 'Unknown Device';
  }
}

// Create singleton instance
const pushNotifications = new PushNotifications();

// Export for use in app.js
export { pushNotifications };

// Also expose globally for LiveView hooks
window.ChoreQuestPush = pushNotifications;
