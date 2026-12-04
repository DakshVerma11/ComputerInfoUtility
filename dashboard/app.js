(function () {
  "use strict";
  const R = window.__DEVICE_REPORT__ || {};

  const METRIC_LABELS = {
    verifiedModel: "Verified Processor Model", vendor: "Silicon Vendor", architecture: "Microarchitecture",
    cpuidSignature: "CPUID Signature", physicalCores: "Physical Cores", logicalThreads: "Logical Threads",
    baseClockMHz: "Base Clock", maxBoostClockMHz: "Max Advertised Boost", cacheL1KB: "L1 Cache",
    cacheL2KB: "L2 Cache", cacheL3KB: "L3 Cache", isaExtensions: "Instruction Sets (ISA)",
    virtualization: "Firmware Virtualization", hypervisorActive: "Hypervisor Active",
    installedTotalGB: "Total Installed RAM", usableByWindowsGB: "Windows Usable RAM",
    availableNowGB: "Available RAM Now", hardwareReservedGB: "Hardware Reserved",
    ddrGeneration: "Memory Generation", operatingSpeedMTs: "Operating Speed", slotsSummary: "Slots Populated",
    channelEstimate: "Channel Mode (Est.)", eccSupport: "ECC Support",
    name: "Adapter Name", pciIds: "PCI Vendor / Device IDs", dedicatedVramMB: "Dedicated VRAM",
    sharedSystemMB: "Shared System Memory", driverVersion: "Driver Version",
    model: "Model", serialNumber: "Serial Number", firmwareVersion: "Firmware Version",
    interface: "True Bus Interface", healthStatus: "SMART / OS Health", temperatureC: "Temperature",
    powerOnHours: "Power-On Hours", powerCycleCount: "Power Cycle Count", ssdRemainingLifePct: "SSD Remaining Life",
    manufacturer: "Manufacturer", chemistry: "Chemistry", designCapacityMWh: "Design Capacity",
    fullChargeMWh: "Full Charge Capacity", batteryHealthPct: "Battery Health", wearPct: "Battery Wear",
    cycleCount: "Cycle Count", currentChargePct: "Current Charge", acConnected: "AC Charger Connected",
    voltageMV: "Voltage", dischargeRateMW: "Discharge Rate", chargeRateMW: "Charge Rate", batteryTempC: "Battery Temperature",
    systemManufacturer: "System Manufacturer", systemModel: "System Model", boardManufacturer: "Motherboard Vendor",
    boardModel: "Motherboard Model", systemSerial: "System Serial", boardSerial: "Board Serial",
    biosVersion: "BIOS/UEFI Version", biosReleaseDate: "BIOS Release Date", firmwareType: "Boot Firmware",
    edition: "Windows Edition", versionBuild: "Version & Build", installDate: "OS Install Date",
    activationStatus: "Activation Status", secureBoot: "Secure Boot", tpm: "TPM Status",
    bitLocker: "BitLocker", defenderStatus: "Windows Defender", mdmCorporateLock: "MDM / Autopilot / Domain Lock"
  };

  const STRESS_LABELS = {
    durationSeconds: "Duration (s)", threadsUsed: "Threads", totalOperations: "Total Operations",
    opsPerSecond: "Ops / Sec", checksumErrors: "Arithmetic Errors", newWheaErrors: "New WHEA Errors",
    throttlingSuspect: "Throttling Suspected", avgUtilPct: "Avg Utilization (%)", peakUtilPct: "Peak Utilization (%)",
    minClockMHz: "Min Clock (MHz)", avgClockMHz: "Avg Clock (MHz)", maxClockMHz: "Max Clock (MHz)",
    minTempC: "Min Temp (C)", avgTempC: "Avg Temp (C)", maxTempC: "Max Temp (C)",
    availBeforeMB: "Available Before (MB)", allocatedMB: "Allocated (MB)", verifiedTotalMB: "Verified Total (MB)",
    iterations: "Iterations", errorsDetected: "Memory Errors", adapterName: "GPU Adapter",
    featureLevel: "D3D Feature Level", dispatches: "Compute Dispatches", dispatchesPerSecond: "Dispatches / Sec",
    newTdrResets: "New TDR Resets", driveIndex: "Drive Index", targetFile: "Read Target",
    seqRead1MB_MBps: "Seq Read 1MB (MB/s)", randomRead4K_MBps: "Random 4K Read (MB/s)",
    randomRead4K_Iops: "Random 4K IOPS", bytesWritten: "Bytes Written (Zero-Write)"
  };

  function encodeUtf8Safe(str) {
    if (typeof TextEncoder !== "undefined") {
      return new TextEncoder().encode(str);
    }
    const clean = String(str).replace(/[\uD800-\uDFFF]/g, "\uFFFD");
    const utf8 = unescape(encodeURIComponent(clean));
    const bytes = new Uint8Array(utf8.length);
    for (let i = 0; i < utf8.length; i++) bytes[i] = utf8.charCodeAt(i);
    return bytes;
  }

  function sha256Hex(str) {
    const bytes = encodeUtf8Safe(str);
    const K = [
      0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,
      0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,
      0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,
      0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,
      0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,
      0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,
      0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,
      0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2
    ];
    const H = [0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19];
    const l = bytes.length;
    const bitLen = l * 8;
    const paddedLen = Math.ceil((l + 9) / 64) * 64;
    const buf = new Uint8Array(paddedLen);
    buf.set(bytes);
    buf[l] = 0x80;
    const view = new DataView(buf.buffer);
    view.setUint32(paddedLen - 4, bitLen >>> 0, false);
    view.setUint32(paddedLen - 8, Math.floor(bitLen / 4294967296), false);

    const W = new Uint32Array(64);
    const rotr = (n, x) => (x >>> n) | (x << (32 - n));
    for (let i = 0; i < paddedLen; i += 64) {
      for (let t = 0; t < 16; t++) W[t] = view.getUint32(i + t * 4, false);
      for (let t = 16; t < 64; t++) {
        const s0 = rotr(7, W[t - 15]) ^ rotr(18, W[t - 15]) ^ (W[t - 15] >>> 3);
        const s1 = rotr(17, W[t - 2]) ^ rotr(19, W[t - 2]) ^ (W[t - 2] >>> 10);
        W[t] = (W[t - 16] + s0 + W[t - 7] + s1) >>> 0;
      }
      let [a, b, c, d, e, f, g, h] = H;
      for (let t = 0; t < 64; t++) {
        const S1 = rotr(6, e) ^ rotr(11, e) ^ rotr(25, e);
        const ch = (e & f) ^ ((~e) & g);
        const t1 = (h + S1 + ch + K[t] + W[t]) >>> 0;
        const S0 = rotr(2, a) ^ rotr(13, a) ^ rotr(22, a);
        const maj = (a & b) ^ (a & c) ^ (b & c);
        const t2 = (S0 + maj) >>> 0;
        h = g; g = f; f = e; e = (d + t1) >>> 0; d = c; c = b; b = a; a = (t1 + t2) >>> 0;
      }
      H[0] = (H[0] + a) >>> 0; H[1] = (H[1] + b) >>> 0; H[2] = (H[2] + c) >>> 0; H[3] = (H[3] + d) >>> 0;
      H[4] = (H[4] + e) >>> 0; H[5] = (H[5] + f) >>> 0; H[6] = (H[6] + g) >>> 0; H[7] = (H[7] + h) >>> 0;
    }
    return H.map(x => x.toString(16).padStart(8, "0")).join("");
  }

  function esc(v) {
    if (v === null || v === undefined) return "";
    return String(v).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");
  }

  function asArray(v) {
    return Array.isArray(v) ? v : (v === null || v === undefined ? [] : [v]);
  }

  function badge(text, cls) {
    const safeCls = String(cls || text || "grey").replace(/\s+/g, "-");
    return `<span class="badge ${esc(safeCls)}">${esc(text)}</span>`;
  }

  function renderMetricRows(obj) {
    if (!obj) return "<tr><td colspan='5'>No data</td></tr>";
    return Object.entries(obj).map(([k, m]) => {
      if (!m || typeof m !== "object" || !("value" in m)) return "";
      const label = METRIC_LABELS[k] || k;
      const val = (m.value === null || m.value === undefined || m.value === "") ? "<span style='color:var(--muted)'>Unavailable</span>" : `${esc(m.value)}${m.unit ? " " + esc(m.unit) : ""}`;
      return `<tr>
        <td><strong>${esc(label)}</strong>${m.notes ? `<div class="meta">${esc(m.notes)}</div>` : ""}</td>
        <td>${val}</td>
        <td>${badge(m.classification, m.classification)} ${badge(m.status, m.status)}</td>
        <td class="mono">${esc(m.source)}<br><span style="color:var(--muted)">${esc(m.method)}</span></td>
        <td>${esc(m.confidence)}</td>
      </tr>`;
    }).join("");
  }

  function renderChart(containerId, title, samples, seriesList, markers, xAxisLabels) {
    const el = document.getElementById(containerId);
    if (!el) return;
    const validAny = seriesList.some(s => samples.some(pt => pt[s.key] !== null && pt[s.key] !== undefined));
    if (!samples || samples.length < 2 || !validAny) {
      el.innerHTML = `<div class="chart-header"><strong>${esc(title)}</strong>${badge("Sensor Unavailable", "unavailable")}</div>
        <div class="meta">No hardware sensor readings available for this metric (often requires Administrator privileges + sensor driver on this device). Not fabricated.</div>`;
      return;
    }

    const W = 820, H = 200, PAD_L = 48, PAD_R = 16, PAD_T = 20, PAD_B = 26;
    let minY = Infinity, maxY = -Infinity;
    seriesList.forEach(s => {
      samples.forEach(pt => {
        const v = pt[s.key];
        if (v !== null && v !== undefined) {
          if (v < minY) minY = v;
          if (v > maxY) maxY = v;
        }
      });
    });
    if (minY === maxY) { minY = Math.max(0, minY - 5); maxY = maxY + 5; }
    const padSpan = (maxY - minY) * 0.1;
    minY = Math.max(0, minY - padSpan);
    maxY = maxY + padSpan;

    const maxX = Math.max(1, samples[samples.length - 1].elapsedSec || samples.length - 1);
    const sx = sec => PAD_L + (sec / maxX) * (W - PAD_L - PAD_R);
    const sy = val => PAD_T + (1 - (val - minY) / (maxY - minY)) * (H - PAD_T - PAD_B);

    const statsHtml = seriesList.map(s => {
      const vals = samples.map(p => p[s.key]).filter(v => v !== null && v !== undefined);
      if (!vals.length) return `${esc(s.label)}: N/A`;
      const mn = Math.min(...vals), mx = Math.max(...vals);
      const av = (vals.reduce((a, b) => a + b, 0) / vals.length).toFixed(1);
      return `<span style="color:${s.color}">● ${esc(s.label)}</span> Min:${mn} Max:${mx} Avg:${av}${esc(s.unit || "")}`;
    }).join(" &nbsp;|&nbsp; ");

    const paths = seriesList.map(s => {
      let d = "";
      samples.forEach((p, idx) => {
        const v = p[s.key];
        if (v === null || v === undefined) return;
        const x = sx(p.elapsedSec ?? idx).toFixed(1);
        const y = sy(v).toFixed(1);
        d += (d === "" ? "M" : "L") + x + "," + y;
      });
      return `<path d="${d}" fill="none" stroke="${s.color}" stroke-width="2" />`;
    }).join("");

    const markerSvg = (markers || []).map((m, mi) => {
      const x = sx(m.elapsedSec || 0).toFixed(1);
      const yOffset = PAD_T + ((mi % 2) * 11);
      return `<line x1="${x}" y1="${PAD_T}" x2="${x}" y2="${H - PAD_B}" stroke="#64748b" stroke-dasharray="3,3" />
              <text x="${x}" y="${yOffset}" fill="#94a3b8" font-size="8.5" text-anchor="middle">${esc(m.label)}</text>`;
    }).join("");

    const xLeftLabel = xAxisLabels ? xAxisLabels[0] : "0s";
    const xRightLabel = xAxisLabels ? xAxisLabels[1] : `${maxX}s`;

    el.innerHTML = `
      <div class="chart-header"><strong>${esc(title)}</strong><div class="chart-stats">${statsHtml}</div></div>
      <svg class="chart-svg" viewBox="0 0 ${W} ${H}">
        <line x1="${PAD_L}" y1="${PAD_T}" x2="${PAD_L}" y2="${H - PAD_B}" stroke="#334155"/>
        <line x1="${PAD_L}" y1="${H - PAD_B}" x2="${W - PAD_R}" y2="${H - PAD_B}" stroke="#334155"/>
        <text x="${PAD_L - 6}" y="${PAD_T + 6}" fill="#94a3b8" font-size="10" text-anchor="end">${maxY.toFixed(0)}</text>
        <text x="${PAD_L - 6}" y="${H - PAD_B}" fill="#94a3b8" font-size="10" text-anchor="end">${minY.toFixed(0)}</text>
        <text x="${PAD_L}" y="${H - 6}" fill="#94a3b8" font-size="10">${esc(xLeftLabel)}</text>
        <text x="${W - PAD_R}" y="${H - 6}" fill="#94a3b8" font-size="10" text-anchor="end">${esc(xRightLabel)}</text>
        ${markerSvg}
        ${paths}
        <line class="hover-line" x1="0" y1="${PAD_T}" x2="0" y2="${H - PAD_B}" stroke="#38bdf8" stroke-width="1" style="display:none"/>
      </svg>
      <div class="chart-tooltip"></div>`;

    const svg = el.querySelector("svg");
    const tip = el.querySelector(".chart-tooltip");
    const hline = el.querySelector(".hover-line");
    svg.addEventListener("mousemove", ev => {
      const rect = svg.getBoundingClientRect();
      const relX = ((ev.clientX - rect.left) / rect.width) * W;
      const targetSec = Math.max(0, Math.min(maxX, ((relX - PAD_L) / (W - PAD_L - PAD_R)) * maxX));
      let best = samples[0], bestDist = Infinity;
      for (const s of samples) {
        const d = Math.abs((s.elapsedSec || 0) - targetSec);
        if (d < bestDist) { bestDist = d; best = s; }
      }
      const lx = sx(best.elapsedSec || 0);
      hline.setAttribute("x1", lx); hline.setAttribute("x2", lx); hline.style.display = "block";
      tip.style.display = "block";
      tip.style.left = Math.min(el.clientWidth - 180, Math.max(8, ev.clientX - el.getBoundingClientRect().left + 12)) + "px";
      tip.style.top = "36px";
      const xShow = best.xLabel ? best.xLabel : `t=${best.elapsedSec}s`;
      const lines = seriesList.map(s => `${esc(s.label)}: <strong>${best[s.key] ?? "N/A"}${esc(s.unit || "")}</strong>`);
      tip.innerHTML = `${esc(xShow)}<br>` + lines.join("<br>");
    });
    svg.addEventListener("mouseleave", () => { tip.style.display = "none"; hline.style.display = "none"; });
  }

  function populate() {
    const sess = R.session || {};
    const sys = R.systemSecurity || {};
    const cpu = R.cpu || {};
    const ram = R.ram || {};
    const gpu = R.gpu || {};
    const sto = R.storage || {};
    const bat = R.battery || {};
    const per = R.peripherals || {};
    const str = R.stressTest || null;

    document.getElementById("header-meta").textContent =
      `Session ${sess.sessionId || "N/A"} • ${sess.startedAt || ""} • ${sess.isAdministrator ? "Administrator" : "Standard User"}`;

    let integrityHtml = "";
    if (R.integrity && window.__CANONICAL_PAYLOAD__) {
      const calc = sha256Hex(window.__CANONICAL_PAYLOAD__);
      const match = (calc === R.integrity.canonicalSha256);
      integrityHtml = match
        ? `${badge("SHA-256 Verified", "Passed")} Report payload matches embedded digest <span class="mono">${esc(calc.slice(0, 16))}...</span>. <em>Note: verifies file integrity after capture, not OS/BIOS authenticity at capture time.</em>`
        : `${badge("SHA-256 Mismatch", "Failed")} Payload was edited after generation!`;
    } else {
      integrityHtml = `${badge("Integrity Metadata Unavailable", "grey")}`;
    }
    document.getElementById("integrity-banner").innerHTML = integrityHtml;

    const mobo = sys.motherboard || {};
    const hwGpus = asArray(gpu.hardwareGpus).map(g => g.name.value).join(", ") || "None";
    const stoSummary = asArray(sto.drives).map(d => `${d.capacityGB.value}GB ${d.interface.value}`).join(" + ") || "None";
    const batHealth = bat.present ? `${bat.summary.batteryHealthPct.value ?? "?"}%` : "N/A (Desktop)";
    const stressResults = asArray(str?.results);
    const stressCard = stressResults.length
      ? `<div class="card"><h3>Stress Test (${esc(str.mode)})</h3><div class="big">${stressResults.map(r => `${esc(r.component)}: ${badge(r.status, r.status)}`).join("<br>")}</div><div class="meta">${asArray(str.telemetry?.samples).length} telemetry samples recorded</div></div>`
      : `<div class="card"><h3>Stress Test</h3><div class="big">${badge("Read-Only Mode", "grey")}</div><div class="meta">Run with -StressMode Quick to test stability</div></div>`;

    document.getElementById("overview-cards").innerHTML = `
      <div class="card"><h3>Device</h3><div class="big">${esc(mobo.systemManufacturer?.value)} ${esc(mobo.systemModel?.value)}</div><div class="meta">Serial: ${esc(mobo.systemSerial?.value)} • BIOS ${esc(mobo.biosVersion?.value)}</div></div>
      <div class="card"><h3>Processor</h3><div class="big">${esc(cpu.summary?.verifiedModel?.value)}</div><div class="meta">${badge(cpu.summary?.verifiedModel?.classification, cpu.summary?.verifiedModel?.status)} ${esc(cpu.summary?.architecture?.value)} • ${esc(cpu.summary?.physicalCores?.value)}C/${esc(cpu.summary?.logicalThreads?.value)}T</div></div>
      <div class="card"><h3>Memory (RAM)</h3><div class="big">${esc(ram.summary?.installedTotalGB?.value)} GB ${esc(ram.summary?.ddrGeneration?.value)}</div><div class="meta">${esc(ram.summary?.operatingSpeedMTs?.value)} MT/s • ${esc(ram.summary?.slotsSummary?.value)}</div></div>
      <div class="card"><h3>Graphics</h3><div class="big">${esc(hwGpus)}</div><div class="meta">Virtual adapters separated: ${asArray(gpu.virtualAdapters).length}</div></div>
      <div class="card"><h3>Storage</h3><div class="big">${esc(stoSummary)}</div><div class="meta">${asArray(sto.drives).length} physical drive(s) inspected</div></div>
      <div class="card"><h3>Battery Health</h3><div class="big">${esc(batHealth)}</div><div class="meta">${bat.present ? `${esc(bat.summary.fullChargeMWh.value)} / ${esc(bat.summary.designCapacityMWh.value)} mWh` : "No battery"}</div></div>
      ${stressCard}
    `;

    const allFindings = [
      ...asArray(cpu.findings), ...asArray(ram.findings), ...asArray(gpu.findings),
      ...asArray(sto.findings), ...asArray(bat.findings), ...asArray(sys.findings), ...asArray(per.findings)
    ];
    const order = { critical: 0, warning: 1, info: 2 };
    allFindings.sort((a, b) => (order[a.severity] ?? 9) - (order[b.severity] ?? 9));
    document.getElementById("findings-list").innerHTML = allFindings.length
      ? allFindings.map(f => {
          const evList = asArray(f.evidence);
          return `<div class="finding ${esc(f.severity)}">
          <h4>${badge(f.severity, f.severity)} [${esc(f.category)}] ${esc(f.title)}</h4>
          <p>${esc(f.summary)}</p>
          ${evList.length ? `<ul>${evList.map(e => `<li>${esc(e)}</li>`).join("")}</ul>` : ""}
          ${f.buyerGuidance ? `<div class="guidance"><strong>Buyer Guidance:</strong> ${esc(f.buyerGuidance)}</div>` : ""}
        </div>`;
        }).join("")
      : `<div class="notice-box">${badge("No Anomalies Flagged", "Passed")} All automated hardware cross-checks completed without suspicious mismatches. Always perform the physical & interactive checks too.</div>`;

    // CPU Tab
    document.getElementById("cpu-metrics").innerHTML = renderMetricRows(cpu.summary);
    const layers = cpu.layers || {};
    const regCores = asArray(layers.registryCores);
    const wmiProcs = asArray(layers.wmiProcessors);
    const smType4 = asArray(layers.smbiosType4);
    document.getElementById("cpu-layers").innerHTML = `
      <tr><td>Windows Registry (CentralProcessor\\0)</td><td class="mono">${esc(regCores[0]?.processorNameString || "N/A")}</td></tr>
      <tr><td>WMI / CIM (Win32_Processor)</td><td class="mono">${esc(wmiProcs[0]?.Name || "N/A")}</td></tr>
      <tr><td>Motherboard SMBIOS Type 4</td><td class="mono">${esc(smType4[0]?.versionString || "N/A")}</td></tr>
      <tr><td>Direct Hardware CPUID (0x80000002..4)</td><td class="mono"><strong>${esc(layers.siliconCpuid?.BrandString || "N/A")}</strong></td></tr>`;

    // RAM Tab
    document.getElementById("ram-metrics").innerHTML = renderMetricRows(ram.summary);
    document.getElementById("ram-modules").innerHTML = asArray(ram.modules).map(m => `<tr>
      <td>${esc(m.locator)}</td><td>${m.populated ? `${esc(m.capacityGB)} GB` : "Empty"}</td>
      <td>${esc(m.ddrType)} / ${esc(m.formFactor)}</td><td>${esc(m.manufacturer)}</td>
      <td class="mono">${esc(m.partNumber)}</td><td>${esc(m.ratedSpeedMHz || "?")} -> ${esc(m.configuredSpeedMHz || "?")} MT/s</td>
    </tr>`).join("");

    // GPU Tab
    document.getElementById("gpu-list").innerHTML = asArray(gpu.hardwareGpus).map(g => `<div class="panel">
      <h3>${esc(g.name.value)} (${esc(g.role)})</h3>
      <table><tbody>${renderMetricRows({ name: g.name, pciIds: g.pciIds, dedicatedVramMB: g.dedicatedVramMB, sharedSystemMB: g.sharedSystemMB, driverVersion: g.driverVersion })}</tbody></table>
    </div>`).join("") || "<p>No PCI GPUs detected.</p>";
    document.getElementById("gpu-virtual").innerHTML = asArray(gpu.virtualAdapters).map(v => `<li>${esc(v.name)} (${esc(v.pnpDeviceId)})</li>`).join("") || "<li>None</li>";

    // Storage Tab
    document.getElementById("storage-list").innerHTML = asArray(sto.drives).map(d => {
      const attrs = asArray(d.smartAttributes);
      return `<div class="panel">
      <h3>Drive #${esc(d.driveIndex)}: ${esc(d.model.value)} (${esc(d.capacityGB.value)} GB ${esc(d.mediaType.value)} / ${esc(d.interface.value)})</h3>
      <table><tbody>${renderMetricRows({ model: d.model, serialNumber: d.serialNumber, firmwareVersion: d.firmwareVersion, interface: d.interface, healthStatus: d.healthStatus, temperatureC: d.temperatureC, powerOnHours: d.powerOnHours, powerCycleCount: d.powerCycleCount, ssdRemainingLifePct: d.ssdRemainingLifePct })}</tbody></table>
      <details style="margin-top:10px"><summary style="cursor:pointer;color:var(--accent)">Show Raw SMART Attributes (${attrs.length})</summary>
        <table><thead><tr><th>ID</th><th>Attribute</th><th>Current</th><th>Worst</th><th>Raw</th><th>Decoded</th></tr></thead>
        <tbody>${attrs.map(a => `<tr><td class="mono">${esc(a.idHex)}</td><td>${esc(a.name)}</td><td>${esc(a.current)}</td><td>${esc(a.worst)}</td><td class="mono">${esc(a.rawValue)}</td><td>${esc(a.decodedValue)}</td></tr>`).join("")}</tbody></table>
      </details>
    </div>`;
    }).join("");

    // Battery Tab
    if (bat.present) {
      let batHtml = renderMetricRows(bat.summary);
      const bats = asArray(bat.batteries);
      if (bats.length > 1) {
        batHtml += `<tr><td colspan="5"><strong>Individual Batteries (${bats.length}):</strong> ${bats.map(b => `${esc(b.id)} (${esc(b.fullChargeMWh)}/${esc(b.designCapacityMWh)} mWh, ${esc(b.healthPct)}%)`).join(" | ")}</td></tr>`;
      }
      document.getElementById("battery-metrics").innerHTML = batHtml;
      const capHist = asArray(bat.capacityHistory);
      if (capHist.length > 1) {
        const histSamples = capHist.map((h, i) => ({ elapsedSec: i, xLabel: `${h.startDate}`, healthPct: h.healthPct, fullChargeMWh: h.fullChargeMWh }));
        renderChart("chart-bat-history", "Historical Battery Health % (from Windows powercfg)", histSamples, [
          { key: "healthPct", label: "Health %", color: "#22c55e", unit: "%" }
        ], [], [capHist[0].startDate || "Start", capHist[capHist.length - 1].endDate || "Latest"]);
      }
    } else {
      document.getElementById("battery-metrics").innerHTML = "<tr><td colspan='5'>No battery detected on this system.</td></tr>";
    }

    // System, Security & Peripherals Tab
    document.getElementById("mobo-metrics").innerHTML = renderMetricRows(sys.motherboard);
    document.getElementById("win-metrics").innerHTML = renderMetricRows(sys.windows);
    document.getElementById("sec-metrics").innerHTML = renderMetricRows(sys.security);
    const ev = sys.eventHistory30d || {};
    document.getElementById("events-summary").innerHTML = `WHEA Hardware Errors (30d): <strong>${esc(ev.wheaHardwareErrors)}</strong> &nbsp;|&nbsp; GPU TDR Resets 4101 (30d): <strong>${esc(ev.gpuTdr4101)}</strong> &nbsp;|&nbsp; Kernel-Power 41 (30d): <strong>${esc(ev.kernelPower41)}</strong>`;

    document.getElementById("touch-status").textContent = `Touchscreen Detected: ${per.displays?.touchscreenPresent ? `Yes (${per.displays.maxTouchPoints} touch points)` : "No"}`;
    document.getElementById("displays-table").innerHTML = asArray(per.displays?.monitors).map(m => `<tr><td>${esc(m.panelName)}</td><td>${esc(m.manufacturerCode)}</td><td>${esc(m.resolution)} @ ${esc(m.refreshRateHz)}Hz</td><td>${esc(m.diagonalInches)}"</td><td>${esc(m.manufactureYear)} W${esc(m.manufactureWeek)}</td></tr>`).join("");
    document.getElementById("net-table").innerHTML = asArray(per.network?.adapters).map(n => `<tr><td>${esc(n.name)}</td><td>${esc(n.type)} ${n.wifiGeneration ? `(${esc(n.wifiGeneration)})` : ""}</td><td>${esc(n.status)}</td><td>${esc(n.linkSpeed)}</td><td class="mono">${esc(n.macAddress)}</td></tr>`).join("");
    document.getElementById("bt-list").innerHTML = asArray(per.network?.bluetooth).map(b => `<li>${esc(b.name)} — ${badge(b.status, b.status === "OK" ? "normal" : "warning")} ${b.version ? `(${esc(b.version)})` : ""}</li>`).join("") || "<li>No Bluetooth adapter detected</li>";

    const mm = per.multimedia || {};
    const pr = per.peripherals || {};
    document.getElementById("peripherals-cards").innerHTML = `
      <div class="card"><h3>Cameras</h3><div class="meta">${asArray(mm.cameras).map(c => `${esc(c.name)} (${esc(c.status)})`).join("<br>") || "None detected"}</div></div>
      <div class="card"><h3>Audio Controllers &amp; Endpoints</h3><div class="meta">${asArray(mm.audioEndpoints).map(a => `${esc(a.name)} (${esc(a.status)})`).join("<br>") || "None"}</div></div>
      <div class="card"><h3>USB / Thunderbolt Controllers</h3><div class="meta">${asArray(pr.usbControllers).map(u => esc(u.name)).join("<br>") || "None"}</div></div>
      <div class="card"><h3>Connected USB &amp; Biometrics</h3><div class="meta">${[...asArray(pr.connectedUsb), ...asArray(pr.biometrics)].map(u => `${esc(u.name)} (${esc(u.status)})`).join("<br>") || "None connected"}</div></div>
    `;

    const pnpErrs = asArray(per.deviceErrors);
    document.getElementById("pnp-errors-table").innerHTML = pnpErrs.length
      ? pnpErrs.map(e => `<tr><td>${esc(e.name)}</td><td>${esc(e.class)}</td><td>${badge("Code " + e.errorCode, "warning")}</td><td>${esc(e.errorText)}</td></tr>`).join("")
      : "<tr><td colspan='4'>No Device Manager error devices detected.</td></tr>";

    // Stress Test Tab
    if (str && stressResults.length) {
      document.getElementById("stress-cards").innerHTML = stressResults.map(r => {
        const rows = Object.entries(r)
          .filter(([k, v]) => !["component", "status", "notes"].includes(k) && v !== null && v !== undefined)
          .map(([k, v]) => `<tr><td>${esc(STRESS_LABELS[k] || k)}</td><td class="mono">${esc(v)}</td></tr>`).join("");
        return `<div class="card">
          <h3>${esc(r.component)} Stress Test</h3>
          <div class="big">${badge(r.status, r.status)}</div>
          <div class="meta">${esc(r.notes)}</div>
          <table style="margin-top:8px"><tbody>${rows}</tbody></table>
        </div>`;
      }).join("");

      const samples = asArray(str.telemetry?.samples);
      const markers = asArray(str.telemetry?.markers);
      if (str.telemetry?.capabilities?.limitations) {
        document.getElementById("stress-sensor-note").innerHTML = `<div class="notice-box warn"><strong>Sensor Transparency:</strong> ${esc(str.telemetry.capabilities.limitations)}</div>`;
      }
      renderChart("chart-cpu-util", "CPU Utilization (%)", samples, [
        { key: "cpuUtilPct", label: "CPU Util", color: "#38bdf8", unit: "%" }
      ], markers);
      renderChart("chart-cpu-clock", "CPU Effective Clock Speed (MHz)", samples, [
        { key: "cpuClockMHz", label: "Clock", color: "#a855f7", unit: " MHz" }
      ], markers);
      renderChart("chart-temps", "Hardware Temperatures (CPU / GPU / Storage)", samples, [
        { key: "cpuTempC", label: "CPU Temp", color: "#ef4444", unit: "C" },
        { key: "gpuTempC", label: "GPU Temp", color: "#f97316", unit: "C" },
        { key: "diskMaxTempC", label: "Disk Max Temp", color: "#eab308", unit: "C" }
      ], markers);
      renderChart("chart-gpu-ram", "GPU Utilization % & RAM Load %", samples, [
        { key: "gpuUtilPct", label: "GPU Util", color: "#22c55e", unit: "%" },
        { key: "ramLoadPct", label: "RAM Load", color: "#38bdf8", unit: "%" }
      ], markers);
      renderChart("chart-bat-drain", "Battery Charge % During Stress", samples, [
        { key: "batteryPct", label: "Battery %", color: "#22c55e", unit: "%" }
      ], markers);
    } else {
      document.getElementById("stress-cards").innerHTML = `<div class="notice-box">No stress test was executed in this Read-Only inspection run. Run <span class="mono">.\\Inspect-Device.ps1 -StressMode Quick</span> to capture live thermal, stability, and performance graphs.</div>`;
    }
  }

  let kbActive = false;
  document.querySelectorAll("nav.tabs button").forEach(btn => {
    btn.addEventListener("click", () => {
      document.querySelectorAll("nav.tabs button").forEach(b => b.classList.remove("active"));
      document.querySelectorAll("section.tab-panel").forEach(p => p.classList.remove("active"));
      btn.classList.add("active");
      document.getElementById("tab-" + btn.dataset.tab).classList.add("active");
      if (btn.dataset.tab !== "interactive" && kbActive) {
        kbActive = false;
        const t = document.getElementById("btn-kb-toggle");
        if (t) t.textContent = "Enable Keyboard Capture";
      }
    });
  });

  document.getElementById("btn-export-json").addEventListener("click", () => {
    const blob = new Blob([JSON.stringify(R, null, 2)], { type: "application/json" });
    const a = document.createElement("a");
    a.href = URL.createObjectURL(blob);
    a.download = `device-inspection-${R.session?.sessionId || "report"}.json`;
    a.click();
  });

  const colors = [
    { bg: "#000000", label: "Pure Black (Check Stuck Pixels & Backlight Bleed)" },
    { bg: "#ffffff", label: "Pure White (Check Dead Pixels & Uniformity)" },
    { bg: "#ff0000", label: "Red Subpixel Check" },
    { bg: "#00ff00", label: "Green Subpixel Check" },
    { bg: "#0000ff", label: "Blue Subpixel Check" },
    { bg: "#808080", label: "50% Gray (Check Banding & Dirty Screen Effect)" },
    { bg: "linear-gradient(90deg, #000, #fff)", label: "Grayscale Gradient" }
  ];
  let colorIdx = 0;
  const overlay = document.getElementById("display-overlay");
  function showOverlayColor() {
    const c = colors[colorIdx];
    overlay.style.background = c.bg;
    overlay.querySelector(".hint").textContent = `${c.label} — Click / Right Arrow for next, ESC to exit (${colorIdx + 1}/${colors.length})`;
  }
  document.getElementById("btn-display-test").addEventListener("click", () => {
    colorIdx = 0; overlay.style.display = "flex"; showOverlayColor();
    if (overlay.requestFullscreen) overlay.requestFullscreen().catch(() => {});
  });
  overlay.addEventListener("click", () => {
    colorIdx++;
    if (colorIdx >= colors.length) {
      overlay.style.display = "none";
      if (document.fullscreenElement) document.exitFullscreen().catch(() => {});
    } else showOverlayColor();
  });
  document.addEventListener("keydown", e => {
    if (overlay.style.display === "flex") {
      if (e.key === "Escape") { overlay.style.display = "none"; if (document.fullscreenElement) document.exitFullscreen().catch(() => {}); }
      else if (e.key === "ArrowRight" || e.key === " ") { overlay.click(); }
    }
  });

  const kbLayout = [
    ["Escape","F1","F2","F3","F4","F5","F6","F7","F8","F9","F10","F11","F12","PrintScreen","Insert","Delete"],
    ["Backquote","Digit1","Digit2","Digit3","Digit4","Digit5","Digit6","Digit7","Digit8","Digit9","Digit0","Minus","Equal","Backspace","Home","PageUp"],
    ["Tab","KeyQ","KeyW","KeyE","KeyR","KeyT","KeyY","KeyU","KeyI","KeyO","KeyP","BracketLeft","BracketRight","Backslash","End","PageDown"],
    ["CapsLock","KeyA","KeyS","KeyD","KeyF","KeyG","KeyH","KeyJ","KeyK","KeyL","Semicolon","Quote","Enter"],
    ["ShiftLeft","KeyZ","KeyX","KeyC","KeyV","KeyB","KeyN","KeyM","Comma","Period","Slash","ShiftRight","ArrowUp"],
    ["ControlLeft","MetaLeft","AltLeft","Space","AltRight","ControlRight","ArrowLeft","ArrowDown","ArrowRight"]
  ];
  const kbGrid = document.getElementById("kb-grid");
  const keyEls = {};
  const lastKeyUp = {};
  kbLayout.forEach(row => {
    const r = document.createElement("div"); r.className = "kb-row";
    row.forEach(code => {
      const k = document.createElement("div"); k.className = "kb-key";
      k.textContent = code.replace("Key", "").replace("Digit", "").replace("Arrow", "");
      if (code === "Space") k.style.minWidth = "180px";
      r.appendChild(k);
      keyEls[code] = k;
    });
    kbGrid.appendChild(r);
  });
  document.getElementById("btn-kb-toggle").addEventListener("click", e => {
    kbActive = !kbActive;
    e.target.textContent = kbActive ? "Disable Keyboard Capture" : "Enable Keyboard Capture";
  });
  window.addEventListener("keydown", e => {
    if (!kbActive) return;
    e.preventDefault();
    const el = keyEls[e.code];
    if (el) {
      el.classList.add("active");
      const now = performance.now();
      if (!e.repeat && lastKeyUp[e.code] && (now - lastKeyUp[e.code]) < 25) {
        el.classList.add("chatter");
        document.getElementById("kb-status").textContent = `Warning: Possible key chatter/bounce (<25ms) detected on ${e.code}!`;
      }
    }
  });
  window.addEventListener("keyup", e => {
    if (!kbActive) return;
    const el = keyEls[e.code];
    if (el) { el.classList.remove("active"); el.classList.add("tested"); lastKeyUp[e.code] = performance.now(); }
  });

  function playTone(panVal, freqStart, freqEnd, durSec) {
    const AC = window.AudioContext || window.webkitAudioContext;
    const ctx = new AC();
    const osc = ctx.createOscillator();
    const gain = ctx.createGain();
    const pan = ctx.createStereoPanner ? ctx.createStereoPanner() : null;
    osc.frequency.setValueAtTime(freqStart, ctx.currentTime);
    if (freqEnd !== freqStart) osc.frequency.exponentialRampToValueAtTime(freqEnd, ctx.currentTime + durSec);
    gain.gain.setValueAtTime(0.18, ctx.currentTime);
    if (pan) { pan.pan.value = panVal; osc.connect(pan); pan.connect(gain); } else { osc.connect(gain); }
    gain.connect(ctx.destination);
    osc.start();
    osc.stop(ctx.currentTime + durSec);
  }
  document.getElementById("btn-spk-left").addEventListener("click", () => playTone(-1, 440, 440, 0.8));
  document.getElementById("btn-spk-right").addEventListener("click", () => playTone(1, 554, 554, 0.8));
  document.getElementById("btn-spk-sweep").addEventListener("click", () => playTone(0, 120, 4000, 2.0));

  let camStream = null, micStream = null;
  document.getElementById("btn-cam-test").addEventListener("click", async () => {
    const msg = document.getElementById("cam-msg");
    if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) {
      msg.textContent = "Browser blocked camera API on file://. Re-run with -ServeDashboard to open over http://127.0.0.1/.";
      return;
    }
    try {
      if (camStream) { camStream.getTracks().forEach(t => t.stop()); camStream = null; document.getElementById("cam-video").srcObject = null; msg.textContent = "Camera stopped."; return; }
      camStream = await navigator.mediaDevices.getUserMedia({ video: true });
      const v = document.getElementById("cam-video");
      v.srcObject = camStream;
      const track = camStream.getVideoTracks()[0];
      const st = track.getSettings ? track.getSettings() : {};
      msg.textContent = `Active: ${track.label} (${st.width || "?"}x${st.height || "?"})`;
    } catch (err) { msg.textContent = "Camera access denied or unavailable: " + err.message; }
  });

  document.getElementById("btn-mic-test").addEventListener("click", async () => {
    const msg = document.getElementById("mic-msg");
    if (!navigator.mediaDevices || !navigator.mediaDevices.getUserMedia) {
      msg.textContent = "Browser blocked microphone API on file://. Re-run with -ServeDashboard to open over http://127.0.0.1/.";
      return;
    }
    try {
      if (micStream) { micStream.getTracks().forEach(t => t.stop()); micStream = null; msg.textContent = "Mic stopped."; return; }
      micStream = await navigator.mediaDevices.getUserMedia({ audio: true });
      const AC = window.AudioContext || window.webkitAudioContext;
      const ctx = new AC();
      const src = ctx.createMediaStreamSource(micStream);
      const analyser = ctx.createAnalyser(); analyser.fftSize = 256;
      src.connect(analyser);
      const data = new Uint8Array(analyser.frequencyBinCount);
      const canvas = document.getElementById("mic-canvas");
      const c2d = canvas.getContext("2d");
      msg.textContent = "Microphone live — speak into mic to see level bar.";
      function draw() {
        if (!micStream) return;
        analyser.getByteFrequencyData(data);
        const avg = data.reduce((a, b) => a + b, 0) / data.length;
        c2d.fillStyle = "#0b1120"; c2d.fillRect(0, 0, canvas.width, canvas.height);
        c2d.fillStyle = avg > 20 ? "#22c55e" : "#38bdf8";
        c2d.fillRect(10, 18, Math.min(canvas.width - 20, avg * 4), 28);
        requestAnimationFrame(draw);
      }
      draw();
    } catch (err) { msg.textContent = "Mic access denied or unavailable: " + err.message; }
  });

  populate();
})();
