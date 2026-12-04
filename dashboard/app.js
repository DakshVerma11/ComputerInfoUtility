(function () {
  "use strict";
  let R = window.__DEVICE_REPORT__ || {};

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

  function gaugeBar(labelLeft, labelRight, pct, fillClass) {
    const clamped = Math.max(0, Math.min(100, Number(pct) || 0));
    return `<div class="gauge-box">
      <div class="gauge-label"><span>${esc(labelLeft)}</span><span class="mono">${esc(labelRight)}</span></div>
      <div class="gauge-track"><div class="gauge-fill ${esc(fillClass)}" style="width:${clamped}%"></div></div>
    </div>`;
  }

  const METRIC_THEAD = `<thead><tr><th>Metric</th><th>Value</th><th>Classification / Status</th><th>Source &amp; Method</th><th>Confidence</th></tr></thead>`;

  function renderMetricRows(obj) {
    if (!obj) return "<tr><td colspan='5'>No data</td></tr>";
    return Object.entries(obj).map(([k, m]) => {
      if (!m || typeof m !== "object" || !("value" in m)) return "";
      const label = METRIC_LABELS[k] || k;
      const val = (m.value === null || m.value === undefined || m.value === "") ? "<span style='color:#64748b'>Unavailable</span>" : `${esc(m.value)}${m.unit ? " " + esc(m.unit) : ""}`;
      return `<tr>
        <td><strong>${esc(label)}</strong>${m.notes ? `<div class="meta">${esc(m.notes)}</div>` : ""}</td>
        <td class="mono">${val}</td>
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
        <div class="meta">No hardware sensor readings available for this metric on this device.</div>`;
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
      return `<line x1="${x}" y1="${PAD_T}" x2="${x}" y2="${H - PAD_B}" stroke="#1f4d36" stroke-dasharray="3,3" />
              <text x="${x}" y="${yOffset}" fill="#6ee7b7" font-size="8.5" text-anchor="middle">${esc(m.label)}</text>`;
    }).join("");

    const xLeftLabel = xAxisLabels ? xAxisLabels[0] : "0s";
    const xRightLabel = xAxisLabels ? xAxisLabels[1] : `${maxX}s`;

    el.innerHTML = `
      <div class="chart-header"><strong>${esc(title)}</strong><div class="chart-stats">${statsHtml}</div></div>
      <svg class="chart-svg" viewBox="0 0 ${W} ${H}">
        <line x1="${PAD_L}" y1="${PAD_T}" x2="${PAD_L}" y2="${H - PAD_B}" stroke="#123524"/>
        <line x1="${PAD_L}" y1="${H - PAD_B}" x2="${W - PAD_R}" y2="${H - PAD_B}" stroke="#123524"/>
        <text x="${PAD_L - 6}" y="${PAD_T + 6}" fill="#6ee7b7" font-size="10" text-anchor="end">${maxY.toFixed(0)}</text>
        <text x="${PAD_L - 6}" y="${H - PAD_B}" fill="#6ee7b7" font-size="10" text-anchor="end">${minY.toFixed(0)}</text>
        <text x="${PAD_L}" y="${H - 6}" fill="#6ee7b7" font-size="10">${esc(xLeftLabel)}</text>
        <text x="${W - PAD_R}" y="${H - 6}" fill="#6ee7b7" font-size="10" text-anchor="end">${esc(xRightLabel)}</text>
        ${markerSvg}
        ${paths}
        <line class="hover-line" x1="0" y1="${PAD_T}" x2="0" y2="${H - PAD_B}" stroke="#00f0ff" stroke-width="1" style="display:none"/>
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
      `HOST: ${sess.machineName || "LOCAL"} // ${sess.startedAt || ""} // ${sess.isAdministrator ? "ELEVATED (ADMIN)" : "STANDARD USER"}`;

    const mobo = sys.motherboard || {};
    const hwGpus = asArray(gpu.hardwareGpus).map(g => g.name.value).join(", ") || "None";
    const stoSummary = asArray(sto.drives).map(d => `${d.capacityGB.value}GB ${d.interface.value}`).join(" + ") || "None";
    const batHealth = bat.present ? `${bat.summary.batteryHealthPct.value ?? "?"}%` : "N/A (Desktop)";
    const stressResults = asArray(str?.results);
    const stressCard = stressResults.length
      ? `<div class="card"><h3>Stress Test (${esc(str.mode)})</h3><div class="big">${stressResults.map(r => `${esc(r.component)}: ${badge(r.status, r.status)}`).join("<br>")}</div><div class="meta">${asArray(str.telemetry?.samples).length} telemetry samples</div></div>`
      : `<div class="card"><h3>Stress Test</h3><div class="big">${badge("Not Run", "grey")}</div><div class="meta">Open the Stress Tests tab to execute</div></div>`;

    document.getElementById("overview-cards").innerHTML = `
      <div class="card"><h3>Device</h3><div class="big">${esc(mobo.systemManufacturer?.value)} ${esc(mobo.systemModel?.value)}</div><div class="meta">Serial: ${esc(mobo.systemSerial?.value)} // BIOS ${esc(mobo.biosVersion?.value)}</div></div>
      <div class="card"><h3>Processor</h3><div class="big">${esc(cpu.summary?.verifiedModel?.value)}</div><div class="meta">${badge(cpu.summary?.verifiedModel?.classification, cpu.summary?.verifiedModel?.status)} ${esc(cpu.summary?.architecture?.value)} // ${esc(cpu.summary?.physicalCores?.value)}C/${esc(cpu.summary?.logicalThreads?.value)}T</div></div>
      <div class="card"><h3>Memory (RAM)</h3><div class="big">${esc(ram.summary?.installedTotalGB?.value)} GB ${esc(ram.summary?.ddrGeneration?.value)}</div><div class="meta">${esc(ram.summary?.operatingSpeedMTs?.value)} MT/s // ${esc(ram.summary?.slotsSummary?.value)}</div></div>
      <div class="card"><h3>Graphics</h3><div class="big">${esc(hwGpus)}</div><div class="meta">Virtual adapters filtered: ${asArray(gpu.virtualAdapters).length}</div></div>
      <div class="card"><h3>Storage</h3><div class="big">${esc(stoSummary)}</div><div class="meta">${asArray(sto.drives).length} physical drive(s)</div></div>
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
          ${f.buyerGuidance ? `<div class="guidance"><strong>Action:</strong> ${esc(f.buyerGuidance)}</div>` : ""}
        </div>`;
        }).join("")
      : `<div class="notice-box">${badge("All Clear", "Passed")} No hardware spoofing or critical component anomalies detected.</div>`;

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
      <tr><td>Direct Silicon CPUID (0x80000002..4)</td><td class="mono" style="color:var(--neon-green)"><strong>${esc(layers.siliconCpuid?.BrandString || "N/A")}</strong></td></tr>`;

    // RAM Tab + Visuals
    const ramTotal = Number(ram.summary?.usableByWindowsGB?.value || ram.summary?.installedTotalGB?.value || 0);
    const ramAvail = Number(ram.summary?.availableNowGB?.value || 0);
    const ramUsed = Math.max(0, ramTotal - ramAvail);
    const ramUsedPct = ramTotal > 0 ? Math.round((ramUsed / ramTotal) * 100) : 0;
    const ramMods = asArray(ram.modules);
    document.getElementById("ram-visuals").innerHTML = `
      <div class="visual-grid">
        ${gaugeBar(`OS Memory In Use (${ramUsed.toFixed(1)} / ${ramTotal.toFixed(1)} GB)`, `${ramUsedPct}%`, ramUsedPct, ramUsedPct > 85 ? "fill-amber" : "fill-cyan")}
        <div class="gauge-box">
          <div class="gauge-label"><span>SMBIOS Memory Slots</span><span class="mono">${esc(ram.summary?.slotsSummary?.value)}</span></div>
          <div class="slot-strip">${ramMods.map(m => `<div class="slot-chip ${m.populated ? "" : "empty"}">${esc(m.locator)}: ${m.populated ? `${esc(m.capacityGB)}GB ${esc(m.ddrType)}` : "EMPTY"}</div>`).join("")}</div>
        </div>
      </div>`;
    document.getElementById("ram-metrics").innerHTML = renderMetricRows(ram.summary);
    document.getElementById("ram-modules").innerHTML = ramMods.map(m => `<tr>
      <td>${esc(m.locator)}</td><td>${m.populated ? `${esc(m.capacityGB)} GB` : "Empty"}</td>
      <td>${esc(m.ddrType)} / ${esc(m.formFactor)}</td><td>${esc(m.manufacturer)}</td>
      <td class="mono">${esc(m.partNumber)}</td><td>${esc(m.ratedSpeedMHz || "?")} -&gt; ${esc(m.configuredSpeedMHz || "?")} MT/s</td>
    </tr>`).join("");

    // GPU Tab
    document.getElementById("gpu-list").innerHTML = asArray(gpu.hardwareGpus).map(g => `<div class="panel">
      <h3>${esc(g.name.value)} (${esc(g.role)})</h3>
      <table>${METRIC_THEAD}<tbody>${renderMetricRows({ name: g.name, pciIds: g.pciIds, dedicatedVramMB: g.dedicatedVramMB, sharedSystemMB: g.sharedSystemMB, driverVersion: g.driverVersion })}</tbody></table>
    </div>`).join("") || "<p>No PCI GPUs detected.</p>";
    document.getElementById("gpu-virtual").innerHTML = asArray(gpu.virtualAdapters).map(v => `<li>${esc(v.name)} <span class="mono" style="color:var(--muted)">(${esc(v.pnpDeviceId)})</span></li>`).join("") || "<li>None</li>";

    // Storage Tab + Visuals
    document.getElementById("storage-list").innerHTML = asArray(sto.drives).map(d => {
      const attrs = asArray(d.smartAttributes);
      const vols = asArray(d.volumes);
      const life = d.ssdRemainingLifePct?.value;
      const temp = d.temperatureC?.value;
      const volBars = vols.map(v => {
        const used = Math.max(0, Number(v.sizeGB) - Number(v.freeGB));
        const pct = v.sizeGB > 0 ? Math.round((used / v.sizeGB) * 100) : 0;
        return gaugeBar(`Volume ${v.driveLetter} (${v.label || v.fileSystem})`, `${used.toFixed(1)} / ${v.sizeGB} GB (${pct}%)`, pct, pct > 90 ? "fill-red" : "fill-cyan");
      }).join("");
      const healthBars = `
        ${life !== null && life !== undefined ? gaugeBar("SSD Remaining Life", `${life}%`, life, life < 30 ? "fill-red" : (life < 70 ? "fill-amber" : "fill-green")) : ""}
        ${temp !== null && temp !== undefined ? gaugeBar("Drive Temperature", `${temp} C`, Math.min(100, Math.round((temp / 75) * 100)), temp >= 55 ? "fill-red" : (temp >= 45 ? "fill-amber" : "fill-green")) : ""}
      `;
      return `<div class="panel">
      <h3>Drive #${esc(d.driveIndex)}: ${esc(d.model.value)} (${esc(d.capacityGB.value)} GB ${esc(d.mediaType.value)} // ${esc(d.interface.value)})</h3>
      <div class="visual-grid">${volBars}${healthBars}</div>
      <table>${METRIC_THEAD}<tbody>${renderMetricRows({ model: d.model, serialNumber: d.serialNumber, firmwareVersion: d.firmwareVersion, interface: d.interface, healthStatus: d.healthStatus, temperatureC: d.temperatureC, powerOnHours: d.powerOnHours, powerCycleCount: d.powerCycleCount, ssdRemainingLifePct: d.ssdRemainingLifePct })}</tbody></table>
      <details style="margin-top:10px"><summary style="cursor:pointer;color:var(--neon-cyan)">Inspect Raw SMART Attributes (${attrs.length})</summary>
        <table style="margin-top:8px"><thead><tr><th>ID</th><th>Attribute</th><th>Current</th><th>Worst</th><th>Raw</th><th>Decoded</th></tr></thead>
        <tbody>${attrs.map(a => `<tr><td class="mono">${esc(a.idHex)}</td><td>${esc(a.name)}</td><td>${esc(a.current)}</td><td>${esc(a.worst)}</td><td class="mono">${esc(a.rawValue)}</td><td>${esc(a.decodedValue)}</td></tr>`).join("")}</tbody></table>
      </details>
    </div>`;
    }).join("");

    // Battery Tab + Visuals
    if (bat.present) {
      const bHealth = Number(bat.summary?.batteryHealthPct?.value || 0);
      const bCharge = Number(bat.summary?.currentChargePct?.value || 0);
      const bFill = bHealth >= 80 ? "fill-green" : (bHealth >= 55 ? "fill-amber" : "fill-red");
      document.getElementById("battery-visuals").innerHTML = `<div class="visual-grid">
        ${gaugeBar(`Battery Health (${bat.summary?.fullChargeMWh?.value || "?"} / ${bat.summary?.designCapacityMWh?.value || "?"} mWh)`, `${bHealth}%`, bHealth, bFill)}
        ${gaugeBar(`Current Charge (${bat.summary?.acConnected?.value ? "AC Connected" : "On Battery"})`, `${bCharge}%`, bCharge, "fill-cyan")}
      </div>`;

      let batHtml = renderMetricRows(bat.summary);
      const bats = asArray(bat.batteries);
      if (bats.length > 1) {
        batHtml += `<tr><td colspan="5"><strong>Individual Batteries (${bats.length}):</strong> ${bats.map(b => `${esc(b.id)} (${esc(b.fullChargeMWh)}/${esc(b.designCapacityMWh)} mWh, ${esc(b.healthPct)}%)`).join(" | ")}</td></tr>`;
      }
      document.getElementById("battery-metrics").innerHTML = batHtml;
      const capHist = asArray(bat.capacityHistory);
      if (capHist.length > 1) {
        const histSamples = capHist.map((h, i) => ({ elapsedSec: i, xLabel: `${h.startDate}`, healthPct: h.healthPct, fullChargeMWh: h.fullChargeMWh }));
        renderChart("chart-bat-history", "Historical Battery Health % (powercfg)", histSamples, [
          { key: "healthPct", label: "Health %", color: "#00ff88", unit: "%" }
        ], [], [capHist[0].startDate || "Start", capHist[capHist.length - 1].endDate || "Latest"]);
      }
    } else {
      document.getElementById("battery-visuals").innerHTML = "";
      document.getElementById("battery-metrics").innerHTML = "<tr><td colspan='5'>No battery detected on this system.</td></tr>";
    }

    // System, Security & Peripherals Tab
    document.getElementById("mobo-metrics").innerHTML = renderMetricRows(sys.motherboard);
    document.getElementById("win-metrics").innerHTML = renderMetricRows(sys.windows);
    document.getElementById("sec-metrics").innerHTML = renderMetricRows(sys.security);
    const ev = sys.eventHistory30d || {};
    document.getElementById("events-summary").innerHTML = `WHEA Hardware Errors (30d): <strong>${esc(ev.wheaHardwareErrors)}</strong> &nbsp;|&nbsp; GPU TDR Resets 4101 (30d): <strong>${esc(ev.gpuTdr4101)}</strong> &nbsp;|&nbsp; Kernel-Power 41 (30d): <strong>${esc(ev.kernelPower41)}</strong>`;

    document.getElementById("touch-status").textContent = `Touchscreen Detected: ${per.displays?.touchscreenPresent ? `Yes (${per.displays.maxTouchPoints} touch points)` : "No"}`;
    document.getElementById("displays-table").innerHTML = asArray(per.displays?.monitors).map(m => `<tr><td>${esc(m.panelName)}</td><td>${esc(m.manufacturerCode)}</td><td class="mono">${esc(m.resolution)} @ ${esc(m.refreshRateHz)}Hz</td><td>${esc(m.diagonalInches)}"</td><td>${esc(m.manufactureYear)} W${esc(m.manufactureWeek)}</td></tr>`).join("");
    document.getElementById("net-table").innerHTML = asArray(per.network?.adapters).map(n => `<tr><td>${esc(n.name)}</td><td>${esc(n.type)} ${n.wifiGeneration ? `(${esc(n.wifiGeneration)})` : ""}</td><td>${esc(n.status)}</td><td>${esc(n.linkSpeed)}</td><td class="mono">${esc(n.macAddress)}</td></tr>`).join("");
    document.getElementById("bt-list").innerHTML = asArray(per.network?.bluetooth).map(b => `<li>${esc(b.name)} - ${badge(b.status, b.status === "OK" ? "normal" : "warning")} ${b.version ? `(${esc(b.version)})` : ""}</li>`).join("") || "<li>No Bluetooth adapter detected</li>";

    const mm = per.multimedia || {};
    const pr = per.peripherals || {};
    document.getElementById("peripherals-cards").innerHTML = `
      <div class="card"><h3>Cameras</h3><div class="meta">${asArray(mm.cameras).map(c => `${esc(c.name)} (${esc(c.status)})`).join("<br>") || "None detected"}</div></div>
      <div class="card"><h3>Audio Endpoints</h3><div class="meta">${asArray(mm.audioEndpoints).map(a => `${esc(a.name)} (${esc(a.status)})`).join("<br>") || "None"}</div></div>
      <div class="card"><h3>USB / Thunderbolt</h3><div class="meta">${asArray(pr.usbControllers).map(u => esc(u.name)).join("<br>") || "None"}</div></div>
      <div class="card"><h3>Connected USB &amp; Biometrics</h3><div class="meta">${[...asArray(pr.connectedUsb), ...asArray(pr.biometrics)].map(u => `${esc(u.name)} (${esc(u.status)})`).join("<br>") || "None connected"}</div></div>
    `;

    const pnpErrs = asArray(per.deviceErrors);
    document.getElementById("pnp-errors-table").innerHTML = pnpErrs.length
      ? pnpErrs.map(e => `<tr><td>${esc(e.name)}</td><td>${esc(e.class)}</td><td>${badge("Code " + e.errorCode, "warning")}</td><td>${esc(e.errorText)}</td></tr>`).join("")
      : "<tr><td colspan='4'>No Device Manager error devices detected.</td></tr>";

    // Stress Test Tab & Live Runner Hint
    const isHttp = window.location.protocol.startsWith("http");
    document.getElementById("stress-runner-mode-hint").textContent = isHttp
      ? "Connected to local PowerShell server (127.0.0.1). Click any test below to execute live and stream results into the charts."
      : "Opened as static offline HTML (file://). Click any test below to copy its PowerShell command, or launch with -ServeDashboard for 1-click browser execution.";

    if (str && stressResults.length) {
      document.getElementById("stress-cards").innerHTML = stressResults.map(r => {
        const rows = Object.entries(r)
          .filter(([k, v]) => !["component", "status", "notes"].includes(k) && v !== null && v !== undefined)
          .map(([k, v]) => `<tr><td>${esc(STRESS_LABELS[k] || k)}</td><td class="mono">${esc(v)}</td></tr>`).join("");
        return `<div class="card">
          <h3>${esc(r.component)}</h3>
          <div class="big">${badge(r.status, r.status)}</div>
          <div class="meta">${esc(r.notes)}</div>
          <table style="margin-top:8px"><thead><tr><th>Parameter</th><th>Measured Result</th></tr></thead><tbody>${rows}</tbody></table>
        </div>`;
      }).join("");

      const samples = asArray(str.telemetry?.samples);
      const markers = asArray(str.telemetry?.markers);
      if (str.telemetry?.capabilities?.limitations) {
        document.getElementById("stress-sensor-note").innerHTML = `<div class="notice-box warn"><strong>Sensor Notice:</strong> ${esc(str.telemetry.capabilities.limitations)}</div>`;
      } else {
        document.getElementById("stress-sensor-note").innerHTML = "";
      }
      renderChart("chart-cpu-util", "CPU Utilization (%)", samples, [
        { key: "cpuUtilPct", label: "CPU Util", color: "#00f0ff", unit: "%" }
      ], markers);
      renderChart("chart-cpu-clock", "CPU Effective Clock Speed (MHz)", samples, [
        { key: "cpuClockMHz", label: "Clock", color: "#c084fc", unit: " MHz" }
      ], markers);
      renderChart("chart-temps", "Hardware Temperatures (CPU / GPU / Storage)", samples, [
        { key: "cpuTempC", label: "CPU Temp", color: "#ff3366", unit: "C" },
        { key: "gpuTempC", label: "GPU Temp", color: "#ffb000", unit: "C" },
        { key: "diskMaxTempC", label: "Disk Max Temp", color: "#00ff88", unit: "C" }
      ], markers);
      renderChart("chart-gpu-ram", "GPU Utilization % & RAM Load %", samples, [
        { key: "gpuUtilPct", label: "GPU Util", color: "#00ff88", unit: "%" },
        { key: "ramLoadPct", label: "RAM Load", color: "#00f0ff", unit: "%" }
      ], markers);
      renderChart("chart-bat-drain", "Battery Charge % During Stress", samples, [
        { key: "batteryPct", label: "Battery %", color: "#00ff88", unit: "%" }
      ], markers);
    } else {
      document.getElementById("stress-cards").innerHTML = `<div class="notice-box">No stress test recorded yet. Use the Stress Test Runner above.</div>`;
    }
  }

  // Stress Test Runner Click Handlers
  document.querySelectorAll(".stress-btn").forEach(btn => {
    btn.addEventListener("click", async () => {
      const mode = btn.dataset.mode;
      const dur = btn.dataset.dur;
      const statusEl = document.getElementById("stress-runner-status");

      if (!window.location.protocol.startsWith("http")) {
        const cmd = `powershell -NoProfile -ExecutionPolicy Bypass -File "$env:LOCALAPPDATA\\DeviceInspector\\Inspect-Device.ps1" -StressMode ${mode} -DurationSeconds ${dur} -ServeDashboard`;
        statusEl.innerHTML = `<div class="stress-cmd-box"><span class="mono">${esc(cmd)}</span><button class="primary" id="btn-copy-stress-cmd">Copy Command</button></div>`;
        const copyBtn = document.getElementById("btn-copy-stress-cmd");
        copyBtn.addEventListener("click", () => {
          if (navigator.clipboard) navigator.clipboard.writeText(cmd).then(() => { copyBtn.textContent = "Copied!"; });
        });
        return;
      }

      document.querySelectorAll(".stress-btn").forEach(b => b.disabled = true);
      statusEl.innerHTML = `<div class="notice-box">${badge("Running", "measured")} Executing <strong>${esc(mode)}</strong> stress test (${esc(dur)}s)... Do not close PowerShell window.</div>`;
      try {
        const resp = await fetch(`/api/stress?mode=${encodeURIComponent(mode)}&duration=${encodeURIComponent(dur)}`, { method: "POST" });
        if (!resp.ok) throw new Error(`HTTP ${resp.status}`);
        const data = await resp.json();
        if (data.stressTest) {
          R.stressTest = data.stressTest;
          populate();
          statusEl.innerHTML = `<div class="notice-box">${badge("Complete", "Passed")} ${esc(mode)} stress test finished. Charts and cards updated below.</div>`;
        } else {
          throw new Error(data.error || "No stressTest payload returned");
        }
      } catch (err) {
        statusEl.innerHTML = `<div class="notice-box warn">${badge("Error", "Failed")} Stress test failed: ${esc(err.message)}</div>`;
      } finally {
        document.querySelectorAll(".stress-btn").forEach(b => b.disabled = false);
      }
    });
  });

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
    overlay.querySelector(".hint").textContent = `${c.label} - Click / Right Arrow for next, ESC to exit (${colorIdx + 1}/${colors.length})`;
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
      msg.textContent = "Microphone live - speak into mic to see level bar.";
      function draw() {
        if (!micStream) return;
        analyser.getByteFrequencyData(data);
        const avg = data.reduce((a, b) => a + b, 0) / data.length;
        c2d.fillStyle = "#020503"; c2d.fillRect(0, 0, canvas.width, canvas.height);
        c2d.fillStyle = avg > 20 ? "#00ff88" : "#00f0ff";
        c2d.fillRect(10, 18, Math.min(canvas.width - 20, avg * 4), 28);
        requestAnimationFrame(draw);
      }
      draw();
    } catch (err) { msg.textContent = "Mic access denied or unavailable: " + err.message; }
  });

  populate();
})();
