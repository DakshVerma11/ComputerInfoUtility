using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using Microsoft.Win32.SafeHandles;

namespace DeviceInspector
{
    public class CpuSiliconInfo
    {
        public bool Supported { get; set; }
        public string Error { get; set; }
        public string Vendor { get; set; }
        public string BrandString { get; set; }
        public int Stepping { get; set; }
        public int BaseModel { get; set; }
        public int BaseFamily { get; set; }
        public int ExtModel { get; set; }
        public int ExtFamily { get; set; }
        public int DisplayFamily { get; set; }
        public int DisplayModel { get; set; }
        public uint RawEax1 { get; set; }
        public int MaxBasicLeaf { get; set; }
        public uint MaxExtLeaf { get; set; }
        public int BaseMhzLeaf16 { get; set; }
        public int MaxMhzLeaf16 { get; set; }
        public int BusMhzLeaf16 { get; set; }
        public bool HypervisorPresent { get; set; }
        public string HypervisorVendor { get; set; }
        public bool IsHyperVRootPartition { get; set; }
        public List<string> IsaFlags { get; set; }
        public int PhysicalCores { get; set; }
        public int LogicalProcessors { get; set; }
        public int EfficiencyClassCount { get; set; }
        public int HybridPCores { get; set; }
        public int HybridECores { get; set; }
        public long L1DataBytes { get; set; }
        public long L1InstructionBytes { get; set; }
        public long L2CacheBytes { get; set; }
        public long L3CacheBytes { get; set; }
    }

    public class NativeDisplayInfo
    {
        public string DeviceName { get; set; }
        public string DeviceString { get; set; }
        public int Width { get; set; }
        public int Height { get; set; }
        public int RefreshRateHz { get; set; }
        public int BitsPerPel { get; set; }
        public bool IsPrimary { get; set; }
    }

    public class SmbiosRecord
    {
        public byte Type { get; set; }
        public byte Length { get; set; }
        public ushort Handle { get; set; }
        public byte[] RawData { get; set; }
        public List<string> Strings { get; set; }
    }

    public class SmbiosDump
    {
        public bool Success { get; set; }
        public string Error { get; set; }
        public int MajorVersion { get; set; }
        public int MinorVersion { get; set; }
        public int RawByteLength { get; set; }
        public List<SmbiosRecord> Records { get; set; }
    }

    public class DxgiAdapterInfo
    {
        public string Description { get; set; }
        public string VendorHex { get; set; }
        public string DeviceHex { get; set; }
        public string SubSysHex { get; set; }
        public uint Revision { get; set; }
        public ulong DedicatedVideoMemoryBytes { get; set; }
        public ulong DedicatedSystemMemoryBytes { get; set; }
        public ulong SharedSystemMemoryBytes { get; set; }
        public string LuidKey { get; set; }
        public uint Flags { get; set; }
        public bool IsSoftware { get; set; }
    }

    public class SmartAttributeEntry
    {
        public byte Id { get; set; }
        public string IdHex { get; set; }
        public ushort Flags { get; set; }
        public byte Current { get; set; }
        public byte Worst { get; set; }
        public long RawValue { get; set; }
    }

    public class DiskSmartResult
    {
        public int DriveIndex { get; set; }
        public bool Opened { get; set; }
        public string Error { get; set; }
        public int BusType { get; set; }
        public bool RemovableMedia { get; set; }
        public bool TemperatureSupported { get; set; }
        public int TemperatureCelsius { get; set; }
        public bool SmartPredictFailureSupported { get; set; }
        public bool PredictFailure { get; set; }
        public bool NvmeHealthSupported { get; set; }
        public byte NvmeCriticalWarning { get; set; }
        public byte NvmeAvailableSpare { get; set; }
        public byte NvmePercentageUsed { get; set; }
        public long NvmePowerOnHours { get; set; }
        public long NvmePowerCycles { get; set; }
        public long NvmeMediaErrors { get; set; }
        public List<SmartAttributeEntry> Attributes { get; set; }
    }

    public class MemoryStatusInfo
    {
        public uint MemoryLoadPct { get; set; }
        public ulong TotalPhysBytes { get; set; }
        public ulong AvailPhysBytes { get; set; }
        public ulong TotalPageFileBytes { get; set; }
        public ulong AvailPageFileBytes { get; set; }
        public ulong TotalVirtualBytes { get; set; }
        public ulong AvailVirtualBytes { get; set; }
    }

    public class CpuStressResult
    {
        public bool Completed { get; set; }
        public bool Cancelled { get; set; }
        public int ThreadsUsed { get; set; }
        public double ElapsedSeconds { get; set; }
        public long TotalOperations { get; set; }
        public double OpsPerSecond { get; set; }
        public long ChecksumErrors { get; set; }
        public string Error { get; set; }
    }

    public class RamStressResult
    {
        public bool Completed { get; set; }
        public bool Cancelled { get; set; }
        public double ElapsedSeconds { get; set; }
        public long BytesAllocated { get; set; }
        public long TotalBytesVerified { get; set; }
        public int Iterations { get; set; }
        public long ErrorsDetected { get; set; }
        public string Error { get; set; }
    }

    public class DiskReadBenchResult
    {
        public bool Completed { get; set; }
        public bool Cancelled { get; set; }
        public string FilePath { get; set; }
        public long FileSizeBytes { get; set; }
        public int BlockSizeBytes { get; set; }
        public bool RandomAccess { get; set; }
        public double ElapsedSeconds { get; set; }
        public long BytesRead { get; set; }
        public long ReadOperations { get; set; }
        public double ThroughputMBps { get; set; }
        public double Iops { get; set; }
        public string Error { get; set; }
    }

    public class GpuStressResult
    {
        public bool Completed { get; set; }
        public bool Cancelled { get; set; }
        public string AdapterName { get; set; }
        public string FeatureLevel { get; set; }
        public double ElapsedSeconds { get; set; }
        public long Dispatches { get; set; }
        public double DispatchesPerSecond { get; set; }
        public string Error { get; set; }
    }

    public static class NativeBridge
    {
        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern IntPtr VirtualAlloc(IntPtr lpAddress, UIntPtr dwSize, uint flAllocationType, uint flProtect);

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool VirtualFree(IntPtr lpAddress, UIntPtr dwSize, uint dwFreeType);

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool VirtualProtect(IntPtr lpAddress, UIntPtr dwSize, uint flNewProtect, out uint lpflOldProtect);

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern uint GetSystemFirmwareTable(uint firmwareTableProviderSignature, uint firmwareTableID, byte[] pFirmwareTableBuffer, uint bufferSize);

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool GetLogicalProcessorInformationEx(int relationshipType, IntPtr buffer, ref int returnedLength);

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool GlobalMemoryStatusEx(ref MEMORYSTATUSEX lpBuffer);

        [DllImport("dxgi.dll")]
        private static extern int CreateDXGIFactory1(ref Guid riid, out IntPtr ppFactory);

        [DllImport("d3d11.dll")]
        private static extern int D3D11CreateDevice(IntPtr pAdapter, int DriverType, IntPtr Software, uint Flags, int[] pFeatureLevels, uint FeatureLevels, uint SDKVersion, out IntPtr ppDevice, out int pFeatureLevel, out IntPtr ppImmediateContext);

        [DllImport("d3dcompiler_47.dll")]
        private static extern int D3DCompile([MarshalAs(UnmanagedType.LPStr)] string pSrcData, UIntPtr SrcDataSize, string pSourceName, IntPtr pDefines, IntPtr pInclude, string pEntrypoint, string pTarget, uint Flags1, uint Flags2, out IntPtr ppCode, out IntPtr ppErrorMsgs);

        [DllImport("kernel32.dll", CharSet = CharSet.Auto, SetLastError = true)]
        private static extern SafeFileHandle CreateFile(string lpFileName, uint dwDesiredAccess, uint dwShareMode, IntPtr lpSecurityAttributes, uint dwCreationDisposition, uint dwFlagsAndAttributes, IntPtr hTemplateFile);

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool DeviceIoControl(SafeFileHandle hDevice, uint dwIoControlCode, byte[] lpInBuffer, int nInBufferSize, byte[] lpOutBuffer, int nOutBufferSize, out int lpBytesReturned, IntPtr lpOverlapped);

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool ReadFile(SafeFileHandle hFile, IntPtr lpBuffer, uint nNumberOfBytesToRead, out uint lpNumberOfBytesRead, IntPtr lpOverlapped);

        [DllImport("kernel32.dll", SetLastError = true)]
        private static extern bool SetFilePointerEx(SafeFileHandle hFile, long liDistanceToMove, out long lpNewFilePointer, uint dwMoveMethod);

        [DllImport("user32.dll")]
        public static extern int GetSystemMetrics(int nIndex);

        [DllImport("ntdll.dll")]
        private static extern int NtQuerySystemInformation(int SystemInformationClass, ref SYSTEM_CODEINTEGRITY_INFORMATION SystemInformation, int SystemInformationLength, out int ReturnLength);

        [StructLayout(LayoutKind.Sequential)]
        private struct SYSTEM_CODEINTEGRITY_INFORMATION
        {
            public uint Length;
            public uint CodeIntegrityOptions;
        }

        public static bool IsTestSigningEnabled()
        {
            try
            {
                SYSTEM_CODEINTEGRITY_INFORMATION sci = new SYSTEM_CODEINTEGRITY_INFORMATION
                {
                    Length = (uint)Marshal.SizeOf(typeof(SYSTEM_CODEINTEGRITY_INFORMATION))
                };
                int ret;
                if (NtQuerySystemInformation(103, ref sci, Marshal.SizeOf(sci), out ret) == 0)
                {
                    return (sci.CodeIntegrityOptions & 0x02u) != 0; // CODEINTEGRITY_OPTION_TESTSIGN
                }
            }
            catch { }
            return false;
        }

        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        private static extern bool EnumDisplayDevices(string lpDevice, uint iDevNum, ref DISPLAY_DEVICE lpDisplayDevice, uint dwFlags);

        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        private static extern bool EnumDisplaySettingsEx(string lpszDeviceName, int iModeNum, ref DEVMODE lpDevMode, uint dwFlags);

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        private struct DISPLAY_DEVICE
        {
            public uint cb;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string DeviceName;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceString;
            public uint StateFlags;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceID;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceKey;
        }

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        private struct DEVMODE
        {
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmDeviceName;
            public ushort dmSpecVersion, dmDriverVersion, dmSize, dmDriverExtra;
            public uint dmFields;
            public int dmPositionX, dmPositionY;
            public uint dmDisplayOrientation, dmDisplayFixedOutput;
            public short dmColor, dmDuplex, dmYResolution, dmTTOption, dmCollate;
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmFormName;
            public ushort dmLogPixels;
            public uint dmBitsPerPel, dmPelsWidth, dmPelsHeight, dmDisplayFlags, dmDisplayFrequency;
            public uint dmICMMethod, dmICMIntent, dmMediaType, dmDitherType, dmReserved1, dmReserved2, dmPanningWidth, dmPanningHeight;
        }

        [StructLayout(LayoutKind.Sequential)]
        private struct MEMORYSTATUSEX
        {
            public uint dwLength;
            public uint dwMemoryLoad;
            public ulong ullTotalPhys;
            public ulong ullAvailPhys;
            public ulong ullTotalPageFile;
            public ulong ullAvailPageFile;
            public ulong ullTotalVirtual;
            public ulong ullAvailVirtual;
            public ulong ullAvailExtendedVirtual;
        }

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        private struct DXGI_ADAPTER_DESC1
        {
            [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)]
            public string Description;
            public uint VendorId;
            public uint DeviceId;
            public uint SubSysId;
            public uint Revision;
            public UIntPtr DedicatedVideoMemory;
            public UIntPtr DedicatedSystemMemory;
            public UIntPtr SharedSystemMemory;
            public uint AdapterLuidLow;
            public int AdapterLuidHigh;
            public uint Flags;
        }

        [ComImport, Guid("770aae78-f26f-4dba-a829-253c83d1b387"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        private interface IDXGIFactory1
        {
            void GetPrivateData(); void SetPrivateData(); void SetPrivateDataInterface(); void GetParent();
            void EnumAdapters(); void MakeWindowAssociation(); void GetWindowAssociation(); void CreateSwapChain();
            void CreateSoftwareAdapter();
            [PreserveSig] int EnumAdapters1(uint adapter, out IDXGIAdapter1 ppAdapter);
        }

        [ComImport, Guid("29038f61-3839-4626-91fd-086879011a05"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        private interface IDXGIAdapter1
        {
            void SetPrivateData(); void SetPrivateDataInterface(); void GetPrivateData(); void GetParent();
            void EnumOutputs(); void GetDesc(); void CheckInterfaceSupport();
            [PreserveSig] int GetDesc1(out DXGI_ADAPTER_DESC1 pDesc);
        }

        [UnmanagedFunctionPointer(CallingConvention.Cdecl)]
        private delegate void CpuIdDelegate(int leaf, int subleaf, int[] regs);

        private static bool ExecuteCpuIdBatch(Func<CpuIdDelegate, bool> action, out string error)
        {
            error = null;
            byte[] asm;
            if (IntPtr.Size == 8)
            {
                // x64 Windows ABI: rcx=leaf, rdx=subleaf, r8=int[] regs
                asm = new byte[] {
                    0x53,                   // push rbx
                    0x89, 0xC8,             // mov eax, ecx
                    0x89, 0xD1,             // mov ecx, edx
                    0x0F, 0xA2,             // cpuid
                    0x41, 0x89, 0x00,       // mov [r8], eax
                    0x41, 0x89, 0x58, 0x04, // mov [r8+4], ebx
                    0x41, 0x89, 0x48, 0x08, // mov [r8+8], ecx
                    0x41, 0x89, 0x50, 0x0C, // mov [r8+12], edx
                    0x5B,                   // pop rbx
                    0xC3                    // ret
                };
            }
            else
            {
                // x86 cdecl: [esp+4]=leaf, [esp+8]=subleaf, [esp+12]=int[] regs
                asm = new byte[] {
                    0x53,                   // push ebx
                    0x57,                   // push edi
                    0x8B, 0x44, 0x24, 0x0C, // mov eax, [esp+12]
                    0x8B, 0x4C, 0x24, 0x10, // mov ecx, [esp+16]
                    0x0F, 0xA2,             // cpuid
                    0x8B, 0x7C, 0x24, 0x14, // mov edi, [esp+20]
                    0x89, 0x07,             // mov [edi], eax
                    0x89, 0x5F, 0x04,       // mov [edi+4], ebx
                    0x89, 0x4F, 0x08,       // mov [edi+8], ecx
                    0x89, 0x57, 0x0C,       // mov [edi+12], edx
                    0x5F,                   // pop edi
                    0x5B,                   // pop ebx
                    0xC3                    // ret
                };
            }

            IntPtr mem = VirtualAlloc(IntPtr.Zero, (UIntPtr)asm.Length, 0x3000, 0x04);
            if (mem == IntPtr.Zero)
            {
                error = "VirtualAlloc failed: " + Marshal.GetLastWin32Error();
                return false;
            }
            try
            {
                Marshal.Copy(asm, 0, mem, asm.Length);
                uint oldProtect;
                if (!VirtualProtect(mem, (UIntPtr)asm.Length, 0x20, out oldProtect))
                {
                    error = "VirtualProtect failed: " + Marshal.GetLastWin32Error();
                    return false;
                }
                CpuIdDelegate fn = (CpuIdDelegate)Marshal.GetDelegateForFunctionPointer(mem, typeof(CpuIdDelegate));
                return action(fn);
            }
            catch (Exception ex)
            {
                error = ex.Message;
                return false;
            }
            finally
            {
                VirtualFree(mem, UIntPtr.Zero, 0x8000);
            }
        }

        public static CpuSiliconInfo GetCpuSiliconInfo()
        {
            CpuSiliconInfo info = new CpuSiliconInfo { IsaFlags = new List<string>() };
            string err;
            bool ok = ExecuteCpuIdBatch((fn) =>
            {
                int[] r = new int[4];
                fn(0, 0, r);
                info.MaxBasicLeaf = r[0];
                byte[] vendorBytes = new byte[12];
                Buffer.BlockCopy(BitConverter.GetBytes(r[1]), 0, vendorBytes, 0, 4);
                Buffer.BlockCopy(BitConverter.GetBytes(r[3]), 0, vendorBytes, 4, 4);
                Buffer.BlockCopy(BitConverter.GetBytes(r[2]), 0, vendorBytes, 8, 4);
                info.Vendor = Encoding.ASCII.GetString(vendorBytes).TrimEnd('\0');

                if (info.MaxBasicLeaf >= 1)
                {
                    fn(1, 0, r);
                    uint eax = unchecked((uint)r[0]);
                    uint ecx = unchecked((uint)r[2]);
                    uint edx = unchecked((uint)r[3]);
                    info.RawEax1 = eax;
                    info.Stepping = (int)(eax & 0xF);
                    info.BaseModel = (int)((eax >> 4) & 0xF);
                    info.BaseFamily = (int)((eax >> 8) & 0xF);
                    info.ExtModel = (int)((eax >> 16) & 0xF);
                    info.ExtFamily = (int)((eax >> 20) & 0xFF);
                    info.DisplayFamily = (info.BaseFamily == 0xF) ? (info.BaseFamily + info.ExtFamily) : info.BaseFamily;
                    info.DisplayModel = (info.BaseFamily == 0x6 || info.BaseFamily == 0xF) ? ((info.ExtModel << 4) + info.BaseModel) : info.BaseModel;

                    if ((edx & (1u << 25)) != 0) info.IsaFlags.Add("SSE");
                    if ((edx & (1u << 26)) != 0) info.IsaFlags.Add("SSE2");
                    if ((ecx & (1u << 0)) != 0) info.IsaFlags.Add("SSE3");
                    if ((ecx & (1u << 9)) != 0) info.IsaFlags.Add("SSSE3");
                    if ((ecx & (1u << 12)) != 0) info.IsaFlags.Add("FMA");
                    if ((ecx & (1u << 19)) != 0) info.IsaFlags.Add("SSE4.1");
                    if ((ecx & (1u << 20)) != 0) info.IsaFlags.Add("SSE4.2");
                    if ((ecx & (1u << 25)) != 0) info.IsaFlags.Add("AES-NI");
                    if ((ecx & (1u << 28)) != 0) info.IsaFlags.Add("AVX");
                    if ((ecx & (1u << 5)) != 0 && info.Vendor == "GenuineIntel") info.IsaFlags.Add("VT-x");

                    info.HypervisorPresent = (ecx & (1u << 31)) != 0;
                    if (info.HypervisorPresent)
                    {
                        int[] hv = new int[4];
                        fn(0x40000000, 0, hv);
                        byte[] hvBytes = new byte[12];
                        Buffer.BlockCopy(BitConverter.GetBytes(hv[1]), 0, hvBytes, 0, 4);
                        Buffer.BlockCopy(BitConverter.GetBytes(hv[2]), 0, hvBytes, 4, 4);
                        Buffer.BlockCopy(BitConverter.GetBytes(hv[3]), 0, hvBytes, 8, 4);
                        info.HypervisorVendor = Encoding.ASCII.GetString(hvBytes).TrimEnd('\0').Trim();
                        if (info.HypervisorVendor == "Microsoft Hv" && hv[0] >= 0x40000003)
                        {
                            int[] priv = new int[4];
                            fn(0x40000003, 0, priv);
                            // Hyper-V TLFS EBX bit 0 = CreatePartitions (Root partition / VBS host)
                            info.IsHyperVRootPartition = (priv[1] & 1) != 0;
                        }
                    }
                }

                if (info.MaxBasicLeaf >= 7)
                {
                    fn(7, 0, r);
                    uint ebx = unchecked((uint)r[1]);
                    if ((ebx & (1u << 3)) != 0) info.IsaFlags.Add("BMI1");
                    if ((ebx & (1u << 5)) != 0) info.IsaFlags.Add("AVX2");
                    if ((ebx & (1u << 8)) != 0) info.IsaFlags.Add("BMI2");
                    if ((ebx & (1u << 16)) != 0) info.IsaFlags.Add("AVX-512F");
                    if ((ebx & (1u << 29)) != 0) info.IsaFlags.Add("SHA");
                }

                if (info.MaxBasicLeaf >= 0x16)
                {
                    fn(0x16, 0, r);
                    info.BaseMhzLeaf16 = r[0] & 0xFFFF;
                    info.MaxMhzLeaf16 = r[1] & 0xFFFF;
                    info.BusMhzLeaf16 = r[2] & 0xFFFF;
                }

                fn(unchecked((int)0x80000000u), 0, r);
                info.MaxExtLeaf = unchecked((uint)r[0]);
                if (info.MaxExtLeaf >= 0x80000001u)
                {
                    fn(unchecked((int)0x80000001u), 0, r);
                    uint ecx = unchecked((uint)r[2]);
                    if ((ecx & (1u << 2)) != 0 && info.Vendor == "AuthenticAMD") info.IsaFlags.Add("AMD-V");
                }
                if (info.MaxExtLeaf >= 0x80000004u)
                {
                    byte[] brand = new byte[48];
                    for (uint i = 0; i < 3; i++)
                    {
                        fn(unchecked((int)(0x80000002u + i)), 0, r);
                        Buffer.BlockCopy(r, 0, brand, (int)i * 16, 16);
                    }
                    info.BrandString = Encoding.ASCII.GetString(brand).TrimEnd('\0').Trim();
                }

                return true;
            }, out err);

            info.Supported = ok;
            info.Error = err;
            PopulateTopologyAndCaches(info);
            return info;
        }

        private static void PopulateTopologyAndCaches(CpuSiliconInfo info)
        {
            // RelationshipProcessorCore = 0
            int len = 0;
            GetLogicalProcessorInformationEx(0, IntPtr.Zero, ref len);
            if (len > 0)
            {
                IntPtr buf = Marshal.AllocHGlobal(len);
                try
                {
                    if (GetLogicalProcessorInformationEx(0, buf, ref len))
                    {
                        int offset = 0;
                        int phys = 0;
                        int logical = 0;
                        HashSet<byte> effClasses = new HashSet<byte>();
                        List<byte> coreClasses = new List<byte>();
                        while (offset < len)
                        {
                            IntPtr cur = IntPtr.Add(buf, offset);
                            int rel = Marshal.ReadInt32(cur, 0);
                            int size = Marshal.ReadInt32(cur, 4);
                            if (size <= 0) break;
                            if (rel == 0)
                            {
                                phys++;
                                byte effClass = Marshal.ReadByte(cur, 9);
                                effClasses.Add(effClass);
                                coreClasses.Add(effClass);
                                ushort groupCount = (ushort)Marshal.ReadInt16(cur, 30);
                                for (int g = 0; g < groupCount; g++)
                                {
                                    long mask = Marshal.ReadIntPtr(cur, 32 + g * (IntPtr.Size + 8)).ToInt64();
                                    logical += CountBits(unchecked((ulong)mask));
                                }
                            }
                            offset += size;
                        }
                        info.PhysicalCores = phys;
                        info.LogicalProcessors = logical;
                        info.EfficiencyClassCount = effClasses.Count;
                        if (effClasses.Count > 1)
                        {
                            byte maxClass = 0;
                            foreach (byte ec in effClasses) { if (ec > maxClass) maxClass = ec; }
                            foreach (byte cc in coreClasses)
                            {
                                if (cc == maxClass) info.HybridPCores++;
                                else info.HybridECores++;
                            }
                        }
                    }
                }
                finally { Marshal.FreeHGlobal(buf); }
            }

            // RelationshipCache = 2 (CACHE_RELATIONSHIP: Level@8, Associativity@9, LineSize@10, CacheSize@12, Type@16)
            len = 0;
            GetLogicalProcessorInformationEx(2, IntPtr.Zero, ref len);
            if (len > 0)
            {
                IntPtr buf = Marshal.AllocHGlobal(len);
                try
                {
                    if (GetLogicalProcessorInformationEx(2, buf, ref len))
                    {
                        int offset = 0;
                        while (offset < len)
                        {
                            IntPtr cur = IntPtr.Add(buf, offset);
                            int rel = Marshal.ReadInt32(cur, 0);
                            int size = Marshal.ReadInt32(cur, 4);
                            if (size <= 0) break;
                            if (rel == 2)
                            {
                                byte level = Marshal.ReadByte(cur, 8);
                                uint cacheSize = unchecked((uint)Marshal.ReadInt32(cur, 12));
                                int cacheType = Marshal.ReadInt32(cur, 16); // 0=Unified, 1=Instruction, 2=Data, 3=Trace
                                if (level == 1 && cacheType == 1) info.L1InstructionBytes += (long)cacheSize;
                                else if (level == 1 && cacheType == 2) info.L1DataBytes += (long)cacheSize;
                                else if (level == 1 && cacheType == 0) { info.L1DataBytes += (long)cacheSize; }
                                else if (level == 2) info.L2CacheBytes += (long)cacheSize;
                                else if (level == 3) info.L3CacheBytes += (long)cacheSize;
                            }
                            offset += size;
                        }
                    }
                }
                finally { Marshal.FreeHGlobal(buf); }
            }
        }

        private static int CountBits(ulong v)
        {
            int c = 0;
            while (v != 0) { v &= (v - 1); c++; }
            return c;
        }

        public static SmbiosDump GetRawSmbios()
        {
            SmbiosDump dump = new SmbiosDump { Records = new List<SmbiosRecord>() };
            try
            {
                const uint RSMB = 0x52534D42;
                uint size = GetSystemFirmwareTable(RSMB, 0, null, 0);
                if (size == 0)
                {
                    dump.Error = "GetSystemFirmwareTable(RSMB) returned 0. Win32Error=" + Marshal.GetLastWin32Error();
                    return dump;
                }
                byte[] buf = new byte[size];
                uint got = GetSystemFirmwareTable(RSMB, 0, buf, size);
                if (got < 8)
                {
                    dump.Error = "SMBIOS buffer too small: " + got;
                    return dump;
                }
                dump.MajorVersion = buf[1];
                dump.MinorVersion = buf[2];
                dump.RawByteLength = (int)got;

                int i = 8; // RawSMBIOSData header is 8 bytes
                while (i + 4 <= got)
                {
                    byte type = buf[i];
                    byte len = buf[i + 1];
                    ushort handle = BitConverter.ToUInt16(buf, i + 2);
                    if (len < 4 || i + len > got) break;

                    byte[] raw = new byte[len];
                    Buffer.BlockCopy(buf, i, raw, 0, len);
                    List<string> strings = new List<string>();
                    int sIdx = i + len;
                    if (sIdx + 1 < got && buf[sIdx] == 0 && buf[sIdx + 1] == 0)
                    {
                        sIdx += 2;
                    }
                    else
                    {
                        while (sIdx < got)
                        {
                            int start = sIdx;
                            while (sIdx < got && buf[sIdx] != 0) sIdx++;
                            strings.Add(Encoding.ASCII.GetString(buf, start, sIdx - start).Trim());
                            if (sIdx < got && buf[sIdx] == 0) sIdx++;
                            if (sIdx < got && buf[sIdx] == 0) { sIdx++; break; }
                        }
                    }
                    dump.Records.Add(new SmbiosRecord
                    {
                        Type = type,
                        Length = len,
                        Handle = handle,
                        RawData = raw,
                        Strings = strings
                    });
                    i = sIdx;
                    if (type == 127) break;
                }
                dump.Success = true;
            }
            catch (Exception ex)
            {
                dump.Error = ex.Message;
            }
            return dump;
        }

        public static List<DxgiAdapterInfo> GetDxgiAdapters()
        {
            List<DxgiAdapterInfo> list = new List<DxgiAdapterInfo>();
            HashSet<string> seenLuids = new HashSet<string>();
            IntPtr pFac = IntPtr.Zero;
            try
            {
                Guid g = new Guid("770aae78-f26f-4dba-a829-253c83d1b387");
                if (CreateDXGIFactory1(ref g, out pFac) != 0) return list;
                IDXGIFactory1 fac = (IDXGIFactory1)Marshal.GetObjectForIUnknown(pFac);
                for (uint i = 0; i < 32; i++)
                {
                    IDXGIAdapter1 adp;
                    if (fac.EnumAdapters1(i, out adp) != 0) break;
                    try
                    {
                        DXGI_ADAPTER_DESC1 d;
                        if (adp.GetDesc1(out d) == 0)
                        {
                            string luid = string.Format("{0:X8}:{1:X8}", d.AdapterLuidHigh, d.AdapterLuidLow);
                            if (seenLuids.Contains(luid)) continue;
                            seenLuids.Add(luid);
                            list.Add(new DxgiAdapterInfo
                            {
                                Description = d.Description != null ? d.Description.Trim() : "",
                                VendorHex = string.Format("{0:X4}", d.VendorId),
                                DeviceHex = string.Format("{0:X4}", d.DeviceId),
                                SubSysHex = string.Format("{0:X8}", d.SubSysId),
                                Revision = d.Revision,
                                DedicatedVideoMemoryBytes = d.DedicatedVideoMemory.ToUInt64(),
                                DedicatedSystemMemoryBytes = d.DedicatedSystemMemory.ToUInt64(),
                                SharedSystemMemoryBytes = d.SharedSystemMemory.ToUInt64(),
                                LuidKey = luid,
                                Flags = d.Flags,
                                IsSoftware = (d.Flags & 2u) != 0
                            });
                        }
                    }
                    finally { Marshal.ReleaseComObject(adp); }
                }
            }
            catch { }
            finally
            {
                if (pFac != IntPtr.Zero) Marshal.Release(pFac);
            }
            return list;
        }

        public static DiskSmartResult QueryDiskSmartUnprivileged(int driveIndex)
        {
            DiskSmartResult res = new DiskSmartResult
            {
                DriveIndex = driveIndex,
                Attributes = new List<SmartAttributeEntry>()
            };
            using (SafeFileHandle h = CreateFile(@"\\.\PhysicalDrive" + driveIndex, 0, 3, IntPtr.Zero, 3, 0, IntPtr.Zero))
            {
                if (h.IsInvalid)
                {
                    res.Error = "CreateFile failed: Win32Error=" + Marshal.GetLastWin32Error();
                    return res;
                }
                res.Opened = true;
                byte[] query = new byte[12];
                byte[] outBuf = new byte[1024];
                int ret;

                // StorageDeviceProperty (0)
                if (DeviceIoControl(h, 0x002D1400, query, query.Length, outBuf, outBuf.Length, out ret, IntPtr.Zero) && ret >= 32)
                {
                    res.RemovableMedia = outBuf[9] != 0;
                    res.BusType = outBuf[28];
                }

                // StorageDeviceTemperatureProperty (11)
                query[0] = 11;
                if (DeviceIoControl(h, 0x002D1400, query, query.Length, outBuf, outBuf.Length, out ret, IntPtr.Zero) && ret >= 24)
                {
                    short temp = BitConverter.ToInt16(outBuf, 16);
                    if (temp > -20 && temp < 120 && temp != 0)
                    {
                        res.TemperatureSupported = true;
                        res.TemperatureCelsius = temp;
                    }
                }

                // IOCTL_STORAGE_PREDICT_FAILURE (0x002D1100)
                byte[] smartBuf = new byte[520];
                if (DeviceIoControl(h, 0x002D1100, null, 0, smartBuf, smartBuf.Length, out ret, IntPtr.Zero) && ret >= 366)
                {
                    res.SmartPredictFailureSupported = true;
                    res.PredictFailure = BitConverter.ToUInt32(smartBuf, 0) != 0;
                    for (int entry = 0; entry < 30; entry++)
                    {
                        int off = 4 + 2 + entry * 12;
                        if (off + 12 > ret) break;
                        byte id = smartBuf[off];
                        if (id == 0) continue;
                        ushort flags = BitConverter.ToUInt16(smartBuf, off + 1);
                        byte cur = smartBuf[off + 3];
                        byte worst = smartBuf[off + 4];
                        long raw = BitConverter.ToUInt32(smartBuf, off + 5) | ((long)BitConverter.ToUInt16(smartBuf, off + 9) << 32);
                        res.Attributes.Add(new SmartAttributeEntry
                        {
                            Id = id,
                            IdHex = string.Format("0x{0:X2}", id),
                            Flags = flags,
                            Current = cur,
                            Worst = worst,
                            RawValue = raw
                        });
                    }
                }

                // NVMe Health Info Log (Log Page 0x02) via StorageDeviceProtocolSpecificProperty (PropertyId=49)
                // ProtocolTypeNvme = 3 (1=Scsi, 2=Ata, 3=Nvme); uses GENERIC_READ handle when unprivileged metadata handle lacks protocol rights
                if (res.Attributes.Count == 0)
                {
                    using (SafeFileHandle hRead = CreateFile(@"\\.\PhysicalDrive" + driveIndex, 0x80000000, 3, IntPtr.Zero, 3, 0, IntPtr.Zero))
                    {
                        SafeFileHandle targetHandle = (!hRead.IsInvalid) ? hRead : h;
                        byte[] nvmeBuf = new byte[600];
                        BitConverter.GetBytes(49).CopyTo(nvmeBuf, 0);    // PropertyId = StorageDeviceProtocolSpecificProperty
                        BitConverter.GetBytes(0).CopyTo(nvmeBuf, 4);     // QueryType = PropertyStandardQuery
                        BitConverter.GetBytes(3).CopyTo(nvmeBuf, 8);     // ProtocolType = ProtocolTypeNvme (3)
                        BitConverter.GetBytes(2).CopyTo(nvmeBuf, 12);    // DataType = NVMeDataTypeLogPage (2)
                        BitConverter.GetBytes(0x02).CopyTo(nvmeBuf, 16); // ProtocolDataRequestValue = Log Page 0x02 (Health)
                        BitConverter.GetBytes(0).CopyTo(nvmeBuf, 20);    // ProtocolDataRequestSubValue = 0
                        BitConverter.GetBytes(40).CopyTo(nvmeBuf, 24);   // ProtocolDataOffset = sizeof(STORAGE_PROTOCOL_SPECIFIC_DATA)
                        BitConverter.GetBytes(512).CopyTo(nvmeBuf, 28);  // ProtocolDataLength = 512
                        if (DeviceIoControl(targetHandle, 0x002D1400, nvmeBuf, 48, nvmeBuf, nvmeBuf.Length, out ret, IntPtr.Zero) && ret >= 8 + 40 + 192)
                        {
                            int logOff = 8 + BitConverter.ToInt32(nvmeBuf, 24);
                            if (logOff + 192 <= ret)
                            {
                                res.NvmeHealthSupported = true;
                                res.NvmeCriticalWarning = nvmeBuf[logOff + 0];
                                int kelvin = BitConverter.ToUInt16(nvmeBuf, logOff + 1);
                                if (kelvin > 200 && kelvin < 400)
                                {
                                    res.TemperatureSupported = true;
                                    res.TemperatureCelsius = kelvin - 273;
                                }
                                res.NvmeAvailableSpare = nvmeBuf[logOff + 3];
                                res.NvmePercentageUsed = nvmeBuf[logOff + 5];
                                res.NvmePowerCycles = BitConverter.ToInt64(nvmeBuf, logOff + 112);
                                res.NvmePowerOnHours = BitConverter.ToInt64(nvmeBuf, logOff + 128);
                                res.NvmeMediaErrors = BitConverter.ToInt64(nvmeBuf, logOff + 160);
                                if (res.NvmeCriticalWarning != 0) res.PredictFailure = true;
                            }
                        }
                    }
                }
            }
            return res;
        }

        public static List<NativeDisplayInfo> GetNativeDisplays()
        {
            List<NativeDisplayInfo> list = new List<NativeDisplayInfo>();
            for (uint i = 0; i < 16; i++)
            {
                DISPLAY_DEVICE dd = new DISPLAY_DEVICE();
                dd.cb = (uint)Marshal.SizeOf(typeof(DISPLAY_DEVICE));
                if (!EnumDisplayDevices(null, i, ref dd, 0)) break;
                if ((dd.StateFlags & 1u) == 0) continue; // DISPLAY_DEVICE_ATTACHED_TO_DESKTOP
                DEVMODE dm = new DEVMODE();
                dm.dmSize = (ushort)Marshal.SizeOf(typeof(DEVMODE));
                if (EnumDisplaySettingsEx(dd.DeviceName, -1 /* ENUM_CURRENT_SETTINGS */, ref dm, 0))
                {
                    list.Add(new NativeDisplayInfo
                    {
                        DeviceName = dd.DeviceName,
                        DeviceString = dd.DeviceString,
                        Width = (int)dm.dmPelsWidth,
                        Height = (int)dm.dmPelsHeight,
                        RefreshRateHz = (int)dm.dmDisplayFrequency,
                        BitsPerPel = (int)dm.dmBitsPerPel,
                        IsPrimary = (dd.StateFlags & 4u) != 0
                    });
                }
            }
            return list;
        }

        public static MemoryStatusInfo GetMemoryStatus()
        {
            MEMORYSTATUSEX ms = new MEMORYSTATUSEX { dwLength = (uint)Marshal.SizeOf(typeof(MEMORYSTATUSEX)) };
            if (!GlobalMemoryStatusEx(ref ms)) return null;
            return new MemoryStatusInfo
            {
                MemoryLoadPct = ms.dwMemoryLoad,
                TotalPhysBytes = ms.ullTotalPhys,
                AvailPhysBytes = ms.ullAvailPhys,
                TotalPageFileBytes = ms.ullTotalPageFile,
                AvailPageFileBytes = ms.ullAvailPageFile,
                TotalVirtualBytes = ms.ullTotalVirtual,
                AvailVirtualBytes = ms.ullAvailVirtual
            };
        }

        public static CpuStressResult RunCpuStress(int durationSeconds, int maxThreads, Func<bool> shouldAbort)
        {
            CpuStressResult result = new CpuStressResult();
            int threads = maxThreads > 0 ? Math.Min(maxThreads, Environment.ProcessorCount) : Environment.ProcessorCount;
            result.ThreadsUsed = threads;
            long totalOps = 0;
            long errors = 0;
            bool aborted = false;
            Stopwatch sw = Stopwatch.StartNew();

            try
            {
                using (CancellationTokenSource cts = new CancellationTokenSource(TimeSpan.FromSeconds(Math.Max(1, durationSeconds))))
                {
                    Task watcher = Task.Run(() =>
                    {
                        while (!cts.IsCancellationRequested)
                        {
                            if (shouldAbort != null && shouldAbort())
                            {
                                aborted = true;
                                cts.Cancel();
                                break;
                            }
                            Thread.Sleep(250);
                        }
                    });

                    Task[] workers = new Task[threads];
                    for (int t = 0; t < threads; t++)
                    {
                        int seed = t + 1;
                        workers[t] = Task.Run(() =>
                        {
                            // Compute golden reference once for a deterministic 1000-step FPU+ALU block
                            double refAcc = seed * 1.123456789;
                            uint refX = (uint)(0x9E3779B9u ^ (uint)seed);
                            for (int k = 0; k < 1000; k++)
                            {
                                refAcc = Math.Sqrt(refAcc * refAcc + 1.000001) * 0.999999 + Math.Sin(k * 0.001);
                                refX ^= refX << 13; refX ^= refX >> 17; refX ^= refX << 5;
                            }

                            long localOps = 0;
                            while (!cts.IsCancellationRequested)
                            {
                                double acc = seed * 1.123456789;
                                uint x = (uint)(0x9E3779B9u ^ (uint)seed);
                                for (int k = 0; k < 1000; k++)
                                {
                                    acc = Math.Sqrt(acc * acc + 1.000001) * 0.999999 + Math.Sin(k * 0.001);
                                    x ^= x << 13; x ^= x >> 17; x ^= x << 5;
                                    localOps++;
                                }
                                if (double.IsNaN(acc) || double.IsInfinity(acc) || x != refX || Math.Abs(acc - refAcc) > 1e-12)
                                {
                                    Interlocked.Increment(ref errors);
                                }
                            }
                            Interlocked.Add(ref totalOps, localOps);
                        });
                    }
                    Task.WaitAll(workers);
                    try { watcher.Wait(500); } catch { }
                }
                sw.Stop();
                result.Completed = !aborted;
                result.Cancelled = aborted;
                result.ElapsedSeconds = Math.Round(sw.Elapsed.TotalSeconds, 2);
                result.TotalOperations = totalOps;
                result.OpsPerSecond = sw.Elapsed.TotalSeconds > 0 ? Math.Round(totalOps / sw.Elapsed.TotalSeconds, 0) : 0;
                result.ChecksumErrors = errors;
            }
            catch (Exception ex)
            {
                result.Error = ex.Message;
            }
            return result;
        }

        public static RamStressResult RunRamStress(int durationSeconds, int maxMegabytes, Func<bool> shouldAbort)
        {
            RamStressResult result = new RamStressResult();
            Stopwatch sw = Stopwatch.StartNew();
            List<byte[]> blocks = new List<byte[]>();
            try
            {
                MemoryStatusInfo mem = GetMemoryStatus();
                if (mem == null)
                {
                    result.Error = "GlobalMemoryStatusEx failed.";
                    return result;
                }
                long safeAvailMb = (long)(mem.AvailPhysBytes / (1024UL * 1024UL)) / 2;
                long targetMb = Math.Max(64, Math.Min(maxMegabytes > 0 ? maxMegabytes : 1024, safeAvailMb));
                const int chunkBytes = 16 * 1024 * 1024;
                int chunks = (int)Math.Max(1, (targetMb * 1024L * 1024L) / chunkBytes);

                for (int i = 0; i < chunks; i++)
                {
                    if (shouldAbort != null && shouldAbort()) { result.Cancelled = true; break; }
                    try
                    {
                        blocks.Add(new byte[chunkBytes]);
                    }
                    catch (OutOfMemoryException)
                    {
                        break;
                    }
                }
                result.BytesAllocated = (long)blocks.Count * chunkBytes;
                if (blocks.Count == 0)
                {
                    result.Error = "Insufficient free memory for safe allocation.";
                    return result;
                }

                byte[] patterns = new byte[] { 0xAA, 0x55, 0xFF, 0x00 };
                int iter = 0;
                while (sw.Elapsed.TotalSeconds < durationSeconds && !result.Cancelled)
                {
                    byte pat = patterns[iter % patterns.Length];
                    for (int b = 0; b < blocks.Count; b++)
                    {
                        if (sw.Elapsed.TotalSeconds >= durationSeconds || (shouldAbort != null && shouldAbort()))
                        {
                            if (shouldAbort != null && shouldAbort()) result.Cancelled = true;
                            break;
                        }
                        byte[] arr = blocks[b];
                        // Test 100% of allocated bytes (stride 1) using full pattern + address mix
                        for (int idx = 0; idx < arr.Length; idx++)
                        {
                            arr[idx] = (byte)(pat ^ (idx & 0xFF));
                        }
                        for (int idx = 0; idx < arr.Length; idx++)
                        {
                            byte expected = (byte)(pat ^ (idx & 0xFF));
                            if (arr[idx] != expected) result.ErrorsDetected++;
                        }
                        result.TotalBytesVerified += arr.Length;
                    }
                    iter++;
                }
                result.Iterations = iter;
                result.Completed = !result.Cancelled;
                result.ElapsedSeconds = Math.Round(sw.Elapsed.TotalSeconds, 2);
            }
            catch (Exception ex)
            {
                result.Error = ex.Message;
            }
            finally
            {
                blocks.Clear();
                GC.Collect();
            }
            return result;
        }

        public static DiskReadBenchResult RunZeroWriteReadBenchmark(string filePath, int blockSizeBytes, int durationSeconds, bool randomAccess)
        {
            return RunZeroWriteReadBenchmark(filePath, blockSizeBytes, durationSeconds, randomAccess, null);
        }

        public static DiskReadBenchResult RunZeroWriteReadBenchmark(string filePath, int blockSizeBytes, int durationSeconds, bool randomAccess, Func<bool> shouldAbort)
        {
            DiskReadBenchResult res = new DiskReadBenchResult
            {
                FilePath = filePath,
                BlockSizeBytes = blockSizeBytes,
                RandomAccess = randomAccess
            };
            const uint GENERIC_READ = 0x80000000;
            const uint FILE_SHARE_READ_WRITE = 3;
            const uint OPEN_EXISTING = 3;
            const uint FILE_FLAG_NO_BUFFERING = 0x20000000;

            IntPtr alignedBuf = VirtualAlloc(IntPtr.Zero, (UIntPtr)blockSizeBytes, 0x3000, 0x04);
            if (alignedBuf == IntPtr.Zero)
            {
                res.Error = "VirtualAlloc failed";
                return res;
            }
            try
            {
                FileInfo fi = new FileInfo(filePath);
                if (!fi.Exists || fi.Length < blockSizeBytes)
                {
                    res.Error = "Target file missing or smaller than block size.";
                    return res;
                }
                res.FileSizeBytes = fi.Length;
                using (SafeFileHandle h = CreateFile(filePath, GENERIC_READ, FILE_SHARE_READ_WRITE, IntPtr.Zero, OPEN_EXISTING, FILE_FLAG_NO_BUFFERING, IntPtr.Zero))
                {
                    if (h.IsInvalid)
                    {
                        res.Error = "CreateFile(NO_BUFFERING) failed: Win32Error=" + Marshal.GetLastWin32Error();
                        return res;
                    }
                    long maxAlignedOffset = ((fi.Length - blockSizeBytes) / 4096L) * 4096L;
                    if (maxAlignedOffset <= 0) maxAlignedOffset = 0;

                    Random rng = new Random(42);
                    Stopwatch sw = Stopwatch.StartNew();
                    long totalBytes = 0;
                    long ops = 0;
                    long seqOffset = 0;

                    while (sw.Elapsed.TotalSeconds < durationSeconds)
                    {
                        if (shouldAbort != null && shouldAbort())
                        {
                            res.Cancelled = true;
                            break;
                        }
                        long targetOffset = seqOffset;
                        if (randomAccess && maxAlignedOffset > 0)
                        {
                            long blocks = maxAlignedOffset / 4096L;
                            targetOffset = (long)(rng.NextDouble() * blocks) * 4096L;
                        }
                        else
                        {
                            seqOffset += blockSizeBytes;
                            if (seqOffset > maxAlignedOffset) seqOffset = 0;
                        }
                        long newPos;
                        if (!SetFilePointerEx(h, targetOffset, out newPos, 0)) break;
                        uint readBytes;
                        if (!ReadFile(h, alignedBuf, (uint)blockSizeBytes, out readBytes, IntPtr.Zero) || readBytes == 0)
                        {
                            seqOffset = 0;
                            continue;
                        }
                        totalBytes += readBytes;
                        ops++;
                    }
                    sw.Stop();
                    res.Completed = !res.Cancelled && ops > 0;
                    res.ElapsedSeconds = Math.Round(sw.Elapsed.TotalSeconds, 2);
                    res.BytesRead = totalBytes;
                    res.ReadOperations = ops;
                    if (sw.Elapsed.TotalSeconds > 0)
                    {
                        res.ThroughputMBps = Math.Round((totalBytes / (1024.0 * 1024.0)) / sw.Elapsed.TotalSeconds, 2);
                        res.Iops = Math.Round(ops / sw.Elapsed.TotalSeconds, 1);
                    }
                }
            }
            catch (Exception ex)
            {
                res.Error = ex.Message;
            }
            finally
            {
                VirtualFree(alignedBuf, UIntPtr.Zero, 0x8000);
            }
            return res;
        }

        [ComImport, Guid("8BA5FB08-5195-40e2-AC58-0D989C3A0102"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
        private interface ID3DBlob
        {
            [PreserveSig] IntPtr GetBufferPointer();
            [PreserveSig] UIntPtr GetBufferSize();
        }

        [StructLayout(LayoutKind.Sequential)]
        private struct D3D11_BUFFER_DESC
        {
            public uint ByteWidth;
            public uint Usage;
            public uint BindFlags;
            public uint CPUAccessFlags;
            public uint MiscFlags;
            public uint StructureByteStride;
        }

        [UnmanagedFunctionPointer(CallingConvention.StdCall)]
        private delegate int D3dCreateBufferDel(IntPtr dev, ref D3D11_BUFFER_DESC pDesc, IntPtr pInit, out IntPtr ppBuf);
        [UnmanagedFunctionPointer(CallingConvention.StdCall)]
        private delegate int D3dCreateUavDel(IntPtr dev, IntPtr pRes, IntPtr pDesc, out IntPtr ppUav);
        [UnmanagedFunctionPointer(CallingConvention.StdCall)]
        private delegate int D3dCreateCsDel(IntPtr dev, IntPtr pCode, UIntPtr len, IntPtr pLink, out IntPtr ppCs);
        [UnmanagedFunctionPointer(CallingConvention.StdCall)]
        private delegate void D3dCsSetUavDel(IntPtr ctx, uint start, uint num, IntPtr[] ppUavs, IntPtr pCounts);
        [UnmanagedFunctionPointer(CallingConvention.StdCall)]
        private delegate void D3dCsSetShaderDel(IntPtr ctx, IntPtr pCs, IntPtr ppLink, uint num);
        [UnmanagedFunctionPointer(CallingConvention.StdCall)]
        private delegate void D3dDispatchDel(IntPtr ctx, uint x, uint y, uint z);
        [UnmanagedFunctionPointer(CallingConvention.StdCall)]
        private delegate void D3dFlushDel(IntPtr ctx);

        private static T GetComVtbl<T>(IntPtr comPtr, int slotIndex)
        {
            IntPtr vtbl = Marshal.ReadIntPtr(comPtr);
            IntPtr fn = Marshal.ReadIntPtr(vtbl, slotIndex * IntPtr.Size);
            return (T)(object)Marshal.GetDelegateForFunctionPointer(fn, typeof(T));
        }

        public static GpuStressResult RunGpuComputeStress(int durationSeconds, Func<bool> shouldAbort)
        {
            return RunGpuComputeStress(durationSeconds, -1, shouldAbort);
        }

        public static GpuStressResult RunGpuComputeStress(int durationSeconds, int preferredAdapterIndex, Func<bool> shouldAbort)
        {
            GpuStressResult res = new GpuStressResult();
            IntPtr dev = IntPtr.Zero, ctx = IntPtr.Zero, blob = IntPtr.Zero, err = IntPtr.Zero;
            IntPtr buf = IntPtr.Zero, uav = IntPtr.Zero, cs = IntPtr.Zero;
            IntPtr pFac = IntPtr.Zero, pChosenAdapter = IntPtr.Zero;
            try
            {
                // Pick specific DXGI adapter or non-software adapter with largest DedicatedVideoMemory (avoids Optimus testing only iGPU!)
                Guid gFac = new Guid("770aae78-f26f-4dba-a829-253c83d1b387");
                if (CreateDXGIFactory1(ref gFac, out pFac) == 0)
                {
                    IDXGIFactory1 fac = (IDXGIFactory1)Marshal.GetObjectForIUnknown(pFac);
                    ulong bestVram = 0;
                    int bestIdx = -1;
                    for (uint idx = 0; idx < 16; idx++)
                    {
                        IDXGIAdapter1 adp;
                        if (fac.EnumAdapters1(idx, out adp) != 0) break;
                        try
                        {
                            DXGI_ADAPTER_DESC1 d;
                            if (adp.GetDesc1(out d) == 0 && (d.Flags & 2u) == 0)
                            {
                                if (preferredAdapterIndex >= 0 && (int)idx == preferredAdapterIndex)
                                {
                                    bestIdx = (int)idx;
                                    res.AdapterName = d.Description != null ? d.Description.Trim() : "";
                                    break;
                                }
                                ulong vram = d.DedicatedVideoMemory.ToUInt64();
                                if (bestIdx < 0 || vram > bestVram)
                                {
                                    bestVram = vram;
                                    bestIdx = (int)idx;
                                    res.AdapterName = d.Description != null ? d.Description.Trim() : "";
                                }
                            }
                        }
                        finally { Marshal.ReleaseComObject(adp); }
                    }
                    if (bestIdx >= 0)
                    {
                        IDXGIAdapter1 chosen;
                        if (fac.EnumAdapters1((uint)bestIdx, out chosen) == 0)
                        {
                            pChosenAdapter = Marshal.GetIUnknownForObject(chosen);
                            Marshal.ReleaseComObject(chosen);
                        }
                    }
                }

                int fl = 0;
                int[] fls = new int[] { 0xb000 }; // D3D_FEATURE_LEVEL_11_0
                int driverType = (pChosenAdapter != IntPtr.Zero) ? 0 /* D3D_DRIVER_TYPE_UNKNOWN */ : 1 /* HARDWARE */;
                int hr = D3D11CreateDevice(pChosenAdapter, driverType, IntPtr.Zero, 0, fls, 1, 7, out dev, out fl, out ctx);
                if (hr != 0)
                {
                    res.Error = string.Format("D3D11CreateDevice failed: 0x{0:X8}", hr);
                    return res;
                }
                res.FeatureLevel = string.Format("0x{0:X}", fl);

                string hlsl = "RWStructuredBuffer<float> buf : register(u0); [numthreads(64,1,1)] void CSMain(uint3 id : SV_DispatchThreadID) { float x = (float)id.x * 0.001f; for(int i=0;i<512;i++){ x = sin(x)*cos(x)+1.0001f; } buf[id.x] = x; }";
                hr = D3DCompile(hlsl, (UIntPtr)hlsl.Length, null, IntPtr.Zero, IntPtr.Zero, "CSMain", "cs_5_0", 0, 0, out blob, out err);
                if (hr != 0)
                {
                    res.Error = string.Format("D3DCompile failed: 0x{0:X8}", hr);
                    return res;
                }
                ID3DBlob b = (ID3DBlob)Marshal.GetObjectForIUnknown(blob);

                var createBuf = GetComVtbl<D3dCreateBufferDel>(dev, 3);
                var createUav = GetComVtbl<D3dCreateUavDel>(dev, 8);
                var createCs = GetComVtbl<D3dCreateCsDel>(dev, 18);

                uint count = 65536;
                D3D11_BUFFER_DESC bd = new D3D11_BUFFER_DESC
                {
                    ByteWidth = count * 4,
                    Usage = 0,
                    BindFlags = 0x80,
                    MiscFlags = 0x40,
                    StructureByteStride = 4
                };
                hr = createBuf(dev, ref bd, IntPtr.Zero, out buf);
                if (hr != 0) { res.Error = "CreateBuffer failed"; return res; }
                hr = createUav(dev, buf, IntPtr.Zero, out uav);
                if (hr != 0) { res.Error = "CreateUAV failed"; return res; }
                hr = createCs(dev, b.GetBufferPointer(), b.GetBufferSize(), IntPtr.Zero, out cs);
                if (hr != 0) { res.Error = "CreateCS failed"; return res; }

                var setUav = GetComVtbl<D3dCsSetUavDel>(ctx, 68);
                var setCs = GetComVtbl<D3dCsSetShaderDel>(ctx, 69);
                var dispatch = GetComVtbl<D3dDispatchDel>(ctx, 41);
                var flush = GetComVtbl<D3dFlushDel>(ctx, 111);

                setUav(ctx, 0, 1, new IntPtr[] { uav }, IntPtr.Zero);
                setCs(ctx, cs, IntPtr.Zero, 0);

                Stopwatch sw = Stopwatch.StartNew();
                long dispatches = 0;
                while (sw.Elapsed.TotalSeconds < Math.Max(1, durationSeconds))
                {
                    if (shouldAbort != null && shouldAbort())
                    {
                        res.Cancelled = true;
                        break;
                    }
                    dispatch(ctx, count / 64, 1, 1);
                    dispatches++;
                    if ((dispatches % 8) == 0)
                    {
                        flush(ctx);
                        Thread.Sleep(4); // Yield gently to keep UI responsive & prevent TDR
                    }
                }
                flush(ctx);
                sw.Stop();
                res.Completed = !res.Cancelled;
                res.ElapsedSeconds = Math.Round(sw.Elapsed.TotalSeconds, 2);
                res.Dispatches = dispatches;
                res.DispatchesPerSecond = sw.Elapsed.TotalSeconds > 0 ? Math.Round(dispatches / sw.Elapsed.TotalSeconds, 1) : 0;
            }
            catch (Exception ex)
            {
                res.Error = ex.Message;
            }
            finally
            {
                if (cs != IntPtr.Zero) Marshal.Release(cs);
                if (uav != IntPtr.Zero) Marshal.Release(uav);
                if (buf != IntPtr.Zero) Marshal.Release(buf);
                if (blob != IntPtr.Zero) Marshal.Release(blob);
                if (err != IntPtr.Zero) Marshal.Release(err);
                if (ctx != IntPtr.Zero) Marshal.Release(ctx);
                if (dev != IntPtr.Zero) Marshal.Release(dev);
                if (pChosenAdapter != IntPtr.Zero) Marshal.Release(pChosenAdapter);
                if (pFac != IntPtr.Zero) Marshal.Release(pFac);
            }
            return res;
        }
    }
}
