// Windows : sorties audio (Core Audio) et appareils Bluetooth (bthprops),
// via un petit module C# compilé par PowerShell (aucune installation).
import 'dart:convert';
import 'dart:io';

const _cs = r'''
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;

namespace LHouse {
  [ComImport, Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
  interface IMMDeviceEnumerator {
    [PreserveSig] int EnumAudioEndpoints(int dataFlow, int stateMask, out IMMDeviceCollection devices);
    [PreserveSig] int GetDefaultAudioEndpoint(int dataFlow, int role, out IMMDevice device);
  }
  [ComImport, Guid("0BD7A1BE-7A1A-44DB-8397-CC5392387B5E"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
  interface IMMDeviceCollection {
    [PreserveSig] int GetCount(out int count);
    [PreserveSig] int Item(int index, out IMMDevice device);
  }
  [ComImport, Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
  interface IMMDevice {
    [PreserveSig] int Activate(ref Guid iid, int ctx, IntPtr p, [MarshalAs(UnmanagedType.IUnknown)] out object o);
    [PreserveSig] int OpenPropertyStore(int access, out IPropertyStore store);
    [PreserveSig] int GetId([MarshalAs(UnmanagedType.LPWStr)] out string id);
  }
  [ComImport, Guid("886d8eeb-8cf2-4446-8d02-cdba1dbdcf99"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
  interface IPropertyStore {
    [PreserveSig] int GetCount(out int c);
    [PreserveSig] int GetAt(int i, out PropertyKey k);
    [PreserveSig] int GetValue(ref PropertyKey k, out PropVariant v);
  }
  [StructLayout(LayoutKind.Sequential)] struct PropertyKey { public Guid fmtid; public int pid; }
  [StructLayout(LayoutKind.Explicit)] struct PropVariant { [FieldOffset(0)] public short vt; [FieldOffset(8)] public IntPtr p; [FieldOffset(16)] public IntPtr p2; }
  [ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")] class MMDeviceEnumerator {}

  [ComImport, Guid("f8679f50-850a-41cf-9c72-430f290290c8"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
  interface IPolicyConfig {
    [PreserveSig] int GetMixFormat(); [PreserveSig] int GetDeviceFormat(); [PreserveSig] int ResetDeviceFormat();
    [PreserveSig] int SetDeviceFormat(); [PreserveSig] int GetProcessingPeriod(); [PreserveSig] int SetProcessingPeriod();
    [PreserveSig] int GetShareMode(); [PreserveSig] int SetShareMode(); [PreserveSig] int GetPropertyValue();
    [PreserveSig] int SetPropertyValue();
    [PreserveSig] int SetDefaultEndpoint([MarshalAs(UnmanagedType.LPWStr)] string id, int role);
  }
  [ComImport, Guid("870af99c-171d-4f9e-af0d-e63df40c2bc9")] class PolicyConfigClient {}

  [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
  struct BtInfo {
    public int dwSize; public ulong Address; public uint ulClassofDevice;
    public int fConnected; public int fRemembered; public int fAuthenticated;
    [MarshalAs(UnmanagedType.ByValArray, SizeConst = 8)] public short[] lastSeen;
    [MarshalAs(UnmanagedType.ByValArray, SizeConst = 8)] public short[] lastUsed;
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 248)] public string szName;
  }
  [StructLayout(LayoutKind.Sequential)]
  struct BtSearch {
    public int dwSize; public int fReturnAuthenticated; public int fReturnRemembered;
    public int fReturnUnknown; public int fReturnConnected; public int fIssueInquiry;
    public byte cTimeoutMultiplier; public IntPtr hRadio;
  }

  public static class Api {
    [DllImport("bthprops.cpl", SetLastError = true)] static extern IntPtr BluetoothFindFirstDevice(ref BtSearch p, ref BtInfo i);
    [DllImport("bthprops.cpl", SetLastError = true)] static extern bool BluetoothFindNextDevice(IntPtr h, ref BtInfo i);
    [DllImport("bthprops.cpl")] static extern bool BluetoothFindDeviceClose(IntPtr h);
    [DllImport("bthprops.cpl")] static extern int BluetoothSetServiceState(IntPtr radio, ref BtInfo i, ref Guid service, int flags);

    static string Esc(string s) { return (s ?? "").Replace("\\", "\\\\").Replace("\"", "\\\""); }

    public static string Audio() {
      var en = (IMMDeviceEnumerator)new MMDeviceEnumerator();
      string def = null; IMMDevice d0;
      if (en.GetDefaultAudioEndpoint(0, 1, out d0) == 0) d0.GetId(out def);
      IMMDeviceCollection col; en.EnumAudioEndpoints(0, 1, out col);
      int n; col.GetCount(out n);
      var key = new PropertyKey { fmtid = new Guid("a45c254e-df1c-4efd-8020-67d146a850e0"), pid = 14 };
      var sb = new StringBuilder("[");
      for (int i = 0; i < n; i++) {
        IMMDevice d; col.Item(i, out d);
        string id; d.GetId(out id);
        IPropertyStore ps; d.OpenPropertyStore(0, out ps);
        PropVariant v; ps.GetValue(ref key, out v);
        string name = v.vt == 31 ? Marshal.PtrToStringUni(v.p) : id;
        if (i > 0) sb.Append(",");
        sb.Append("{\"id\":\"" + Esc(id) + "\",\"name\":\"" + Esc(name) + "\",\"default\":" + (id == def ? "true" : "false") + "}");
      }
      return sb.Append("]").ToString();
    }

    public static void SetDefault(string id) {
      var pc = (IPolicyConfig)new PolicyConfigClient();
      for (int r = 0; r < 3; r++) pc.SetDefaultEndpoint(id, r);
    }

    static List<BtInfo> Paired() {
      var list = new List<BtInfo>();
      var p = new BtSearch { fReturnAuthenticated = 1, fReturnRemembered = 1, fReturnConnected = 1 };
      p.dwSize = Marshal.SizeOf(typeof(BtSearch));
      var i = new BtInfo(); i.dwSize = Marshal.SizeOf(typeof(BtInfo));
      IntPtr h = BluetoothFindFirstDevice(ref p, ref i);
      if (h == IntPtr.Zero) return list;
      do { list.Add(i); i = new BtInfo(); i.dwSize = Marshal.SizeOf(typeof(BtInfo)); } while (BluetoothFindNextDevice(h, ref i));
      BluetoothFindDeviceClose(h);
      return list;
    }

    public static string Bluetooth() {
      var sb = new StringBuilder("[");
      bool first = true;
      foreach (var i in Paired()) {
        // Classe d'appareil : 0x04 = audio (AirPods, casques), 0x05 = périphérique (manettes)
        uint major = (i.ulClassofDevice >> 8) & 0x1F;
        string kind = major == 4 ? "audio" : major == 5 ? "controller" : "other";
        if (!first) sb.Append(",");
        first = false;
        sb.Append("{\"address\":\"" + i.Address.ToString("X12") + "\",\"name\":\"" + Esc(i.szName) + "\",\"connected\":" + (i.fConnected != 0 ? "true" : "false") + ",\"kind\":\"" + kind + "\"}");
      }
      return sb.Append("]").ToString();
    }

    // Services audio : A2DP (écoute) et mains libres.
    static readonly Guid[] AudioServices = {
      new Guid("0000110b-0000-1000-8000-00805f9b34fb"),
      new Guid("0000111e-0000-1000-8000-00805f9b34fb"),
    };

    public static string Connect(string address, bool on) {
      foreach (var i0 in Paired()) {
        var i = i0;
        if (i.Address.ToString("X12") != address) continue;
        foreach (var g0 in AudioServices) {
          var g = g0;
          // Désactiver puis réactiver le service force Windows à se connecter.
          BluetoothSetServiceState(IntPtr.Zero, ref i, ref g, 0);
          if (on) BluetoothSetServiceState(IntPtr.Zero, ref i, ref g, 1);
        }
        return "ok";
      }
      return "introuvable";
    }
  }
}
''';

File? _script;

/// Lance une commande du module C# et renvoie sa sortie.
Future<String> _run(String command) async {
  final dir = Directory(
    '${Platform.environment['APPDATA'] ?? Directory.systemTemp.path}\\Maison',
  )..createSync(recursive: true);
  final cs = File('${dir.path}\\lhouse-audio.cs');
  if (_script == null || !cs.existsSync()) {
    cs.writeAsStringSync(_cs);
    _script = cs;
  }
  final ps =
      '\$ErrorActionPreference = "Stop"; '
      'Add-Type -TypeDefinition (Get-Content -Raw -LiteralPath "${cs.path}") -Language CSharp; '
      '[Console]::OutputEncoding = [Text.Encoding]::UTF8; '
      '$command';
  final r = await Process.run('powershell.exe', [
    '-NoProfile',
    '-NonInteractive',
    '-ExecutionPolicy',
    'Bypass',
    '-Command',
    ps,
  ], stdoutEncoding: utf8);
  if (r.exitCode != 0) {
    throw Exception('${r.stderr}'.trim().split('\n').first);
  }
  return '${r.stdout}'.trim();
}

String _q(String s) => "'${s.replaceAll("'", "''")}'";

Future<Map<String, dynamic>> winAudio() async {
  final out = await _run(
    'Write-Output ([LHouse.Api]::Audio()); Write-Output "|"; '
    'Write-Output ([LHouse.Api]::Bluetooth())',
  );
  final parts = out.split('|');
  return {
    'outputs': jsonDecode(parts.first.trim()),
    'bluetooth': parts.length > 1 ? jsonDecode(parts[1].trim()) : [],
  };
}

Future<void> winSetOutput(String id) =>
    _run('[LHouse.Api]::SetDefault(${_q(id)})');

Future<void> winBluetooth(String address, bool connect) => _run(
  '[LHouse.Api]::Connect(${_q(address)}, \$${connect ? 'true' : 'false'})',
);
