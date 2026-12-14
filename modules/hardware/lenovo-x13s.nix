# ThinkPad X13s (Qualcomm SC8280XP / Snapdragon 8cx Gen 3)
# Aligned with nixos-hardware/lenovo/thinkpad/x13s
_:
let
  wifiMac = "98:d6:a5:99:05:a7";
in
{
  flake.modules.nixos."hardware/lenovo-x13s" =
    {
      lib,
      pkgs,
      ...
    }:
    {
      hardware.deviceTree = {
        enable = true;
        filter = lib.mkDefault "sc8280xp-lenovo-thinkpad-x13s*.dtb";
        name = lib.mkDefault "qcom/sc8280xp-lenovo-thinkpad-x13s.dtb";
      };
      # 2026-08: sc8280xp GPI DMA 回归 —— dtsi 的 dma-channel-mask 用了 0xfff/0x1fff
      # 全部通道，而 X13s 实际只有 HLOS 可用的通道 0-1（DSDT 显示 0x3）。
      # raid456/async_tx 等公共 DMA 消费者触发遍历非法通道 → 偶发固件级硬复位
      # （表现为重启要进两次 systemd-boot）。驱动侧修复（DMA_PRIVATE）已合入 v7.2，
      # 但 v7.2 在本机仍无法稳定启动（多次硬复位，只能退回 7.1.x）。DT 掩码系列
      # 仍在评审。若需本地覆写，hardware.deviceTree.overlays 是天然落点。

      boot = {
        # 跟随 nixpkgs 的默认 LTS 内核，避开 X13s 上不稳定的最新内核分支。
        kernelPackages = pkgs.linuxPackages;
        # hardware.deviceTree 会让 systemd-boot 加载内核自带的 DTB
        # （启动项里的 `devicetree /EFI/nixos/*-dtbs-filtered-*`），因此不需要 dtb= 参数。
        # 固件通过 UEFI configuration table 提供的 DT 只在未指定 DTB 时才会被使用。
        kernelParams = [
          "clk_ignore_unused"
          "pd_ignore_unused"
          "arm64.nopauth"
          "console=tty0"
        ];

        initrd.kernelModules = [
          "nvme"
          "phy-qcom-qmp-pcie"
          # "pcie-qcom" # no longer a module since 6.12
          "i2c-core"
          "i2c-hid"
          "i2c-hid-of"
          "i2c-qcom-geni"
          "leds_qcom_lpg"
          "pwm_bl"
          "qrtr"
          "pmic_glink_altmode"
          "gpio_sbu_mux"
          "phy-qcom-qmp-combo"
          "gpucc_sc8280xp"
          "dispcc_sc8280xp"
          "phy_qcom_edp"
          "panel-edp"
          "msm"
          "btrfs"
        ];

        kernelModules = [
          "phy-qcom-qmp-pcie"
          "i2c-qcom-geni"
          "i2c-hid"
          "i2c-hid-of"
          "leds_qcom_lpg"
          "pwm_bl"
          "qrtr"
          "pmic_glink_altmode"
          "gpio_sbu_mux"
          "phy-qcom-qmp-combo"
          "gpucc_sc8280xp"
          "dispcc_sc8280xp"
          "phy_qcom_edp"
          "panel-edp"
          "msm"
        ];
      };

      hardware.enableRedistributableFirmware = true;

      networking.useDHCP = lib.mkDefault true;
      # https://wiki.gentoo.org/wiki/NetworkManager#Failed_to_add_new_connection:_802.1x_connections_must_have_IWD_provisioning_files
      networking.networkmanager.wifi.backend = "wpa_supplicant";

      systemd.services.bluetooth-x13s-mac = {
        wantedBy = [ "multi-user.target" ];
        before = [ "bluetooth.service" ];
        requiredBy = [ "bluetooth.service" ];
        after = [ "sys-subsystem-bluetooth-devices-hci0.device" ];
        wants = [ "sys-subsystem-bluetooth-devices-hci0.device" ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          # The controller starts "unconfigured" and is absent from `btmgmt
          # info` until it has a public address. Wait for it to show up in
          # `btmgmt config`, then set a stable locally administered address.
          # btmgmt is interactive; feed it "yes" so it does not exit on EOF.
          ExecStart = pkgs.writeShellScript "x13s-bt-mac" ''
            for attempt in {1..20}; do
              if ${pkgs.coreutils}/bin/timeout 1 \
                ${pkgs.bluez}/bin/btmgmt --index 0 config 2>/dev/null \
                | ${pkgs.gnugrep}/bin/grep -q 'public-address'; then
                break
              fi
              ${pkgs.coreutils}/bin/sleep 0.25
            done

            id=$(${pkgs.coreutils}/bin/cat /sys/devices/soc0/serial_number 2>/dev/null || true)
            [ -n "$id" ] || id=$(${pkgs.coreutils}/bin/cat /etc/machine-id)
            digest=$(printf 'bt:%s' "$id" | ${pkgs.coreutils}/bin/sha256sum | ${pkgs.coreutils}/bin/cut -c1-10)
            address="02:''${digest:0:2}:''${digest:2:2}:''${digest:4:2}:''${digest:6:2}:''${digest:8:2}"
            ${pkgs.coreutils}/bin/yes 2>/dev/null | ${pkgs.bluez}/bin/btmgmt public-addr "$address" || true
          '';
        };
      };

      services.udev.extraRules = ''
        ACTION=="add", SUBSYSTEM=="dma_heap", KERNEL=="linux,cma", GROUP="video", MODE="0660"
        ACTION=="add", SUBSYSTEM=="dma_heap", KERNEL=="system", GROUP="video", MODE="0660"
        ACTION=="add", SUBSYSTEM=="net", KERNELS=="0006:01:00.0", RUN+="${pkgs.iproute2}/bin/ip link set dev $name address ${wifiMac}"
      '';

      # X13s TPM is non-functional — disable all TPM2 systemd units to avoid 90s boot timeout
      # BIOS does not have an option to disable TPM
      # systemd.tpm2.enable = false removes upstream TPM units entirely;
      # enable=false on individual units creates a symlink to /dev/null (same as systemctl mask)
      boot.initrd.systemd.tpm2.enable = false;
      systemd.tpm2.enable = false;
      systemd.services.systemd-pcrmachine.enable = false;
    };
}
