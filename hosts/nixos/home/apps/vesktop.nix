{
  programs.vesktop = {
    enable = true;
    mutableSettings = true;
    settings = {
      discordBranch = "stable";
      arRPC = true;
      minimizeToTray = false;
      checkUpdates = false;
      webRTCIPHandlingPolicy = "default_public_and_private_interfaces";
    };

    vencord.settings = {
      autoUpdate = false;
      autoUpdateNotification = false;
      notifyAboutUpdates = false;
      plugins = {
        UserMessagesPronouns.enabled = true;
        CopyFileContents.enabled = true;
        AlwaysTrust.enable = true;
        BetterGifPicker.enable = true;
        ClearURLs.enable = true;
        FakeNitro.enabled = true;
        WhoReacted.enabled = true;
        VolumeBooster.enabled = true;
        MessageLogger.enabled = true;

        ShikiCodeblocks.enable = true;
        MessageClickActions = {
          enabled = true;
          requireModifier = true;
        };
      };
    };
  };
}
