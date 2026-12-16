String describeDelivery(String code) {
  if (code == 'accepted/phone') {
    return 'Air accepted the command. Phone reminder posted.';
  }
  if (code == 'accepted/NOTIFICATIONS') {
    return 'Air accepted the command. Phone alerts are blocked.';
  }
  if (code.endsWith('/phone')) {
    return 'Wrist unconfirmed. Phone reminder posted.';
  }
  if (code.endsWith('/NOTIFICATIONS')) {
    return 'Wrist unconfirmed. Phone alerts are blocked.';
  }
  return switch (code) {
    'accepted' => 'Air accepted the command. Strength verified.',
    'queued' =>
      'Test queued for 8 seconds from now. Lock your iPhone to try it.',
    'phone' => 'Phone reminder posted.',
    'NOTIFICATIONS' => 'Allow notifications in Settings.',
    'AIR_NOT_FOUND' =>
      'Pair your Air in Google Health on this phone, then try again.',
    'BLUETOOTH_OFF' => 'Turn on Bluetooth, then try again.',
    'BLUETOOTH_PERMISSION' =>
      'Allow Nearby devices in Settings to reach your Air.',
    'BUSY' || 'HANDSHAKE_TIMEOUT' =>
      'The Air is busy. Wait for Google Health to finish syncing.',
    'HAPTIC_UNCONFIRMED' =>
      'No confirmation from the Air. It may have vibrated already.',
    'HAPTIC_READ_FAILED' ||
    'UNSUPPORTED_INTENSITY' => 'Check that vibration is on in Google Health.',
    _ => 'No confirmation ($code). Check Bluetooth and keep the Air nearby.',
  };
}
