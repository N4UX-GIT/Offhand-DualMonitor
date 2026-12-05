// Offhand macOS helper: spans WoW across two Mac displays and writes the addon's display topology.
// Offhand and Offhand Companion are designed and made by N4UX (github.com/N4UX-GIT/Offhand-DualMonitor).
// build-mac-app.sh builds it into "Offhand Helper.app" on your own Mac.
//
//   osascript -l JavaScript offhand-mac.js             pick the displays, write the topology, place WoW
//   osascript -l JavaScript offhand-mac.js --list      list the displays and stop
//   osascript -l JavaScript offhand-mac.js --dry-run   show what would be written and where WoW would go
//   osascript -l JavaScript offhand-mac.js --restore   put the inert topology back and return WoW to one display
//   options: --main N --workspace N (display numbers from --list), --wow "<_forever_ folder>", --no-move,
//            --process "<WoW's process name>" (default: any containing "World of Warcraft")
//
// Experimental. Its output is the Windows Companion's schema 1 (DUAL_DISPLAY) CompanionTopology.lua, in the
// same format, so the addon needs nothing Mac-specific. The first part of this file (OffhandMac) is
// platform-neutral and tested off the Mac (tests/mac-helper.test.js, tests/mac-helper-topology.lua); the
// part after it talks to macOS through JavaScript for Automation (built into macOS, nothing to install).
// See Companion/macOS.md.

var OffhandMac = (function () {
	"use strict";

	var VERSION = "macOS helper 0.1.0";   // (not a release number: the addon records it as unknown, no warning)
	var DEFAULT_WOW = "/Applications/World of Warcraft/_forever_";
	// the addon's packaged Core/CompanionTopology.lua (CRLF, as .gitattributes checks *.lua out for the package)
	var INERT =
		"-- Offhand Companion replaces this file with an exact display-topology snapshot.\r\n" +
		"-- Keeping the packaged copy inert preserves manual spanning and older Companion\r\n" +
		"-- versions while allowing a current Companion to provide monitor rectangles.\r\n" +
		"OffhandCompanionTopology = nil\r\n";

	function luaString(value) {
		return "\"" + String(value == null ? "" : value).replace(/\\/g, "\\\\").replace(/"/g, "\\\"") + "\"";
	}

	// Rectangles here are in macOS points, Cocoa's way: origin at the primary display's bottom-left, y up.
	function right(r) { return r.x + r.width; }
	function top(r) { return r.y + r.height; }
	function union(rects) {
		var x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
		rects.forEach(function (r) {
			x0 = Math.min(x0, r.x); y0 = Math.min(y0, r.y);
			x1 = Math.max(x1, right(r)); y1 = Math.max(y1, top(r));
		});
		return { x: x0, y: y0, width: x1 - x0, height: y1 - y0 };
	}
	function intersect(a, b) {
		var x0 = Math.max(a.x, b.x), y0 = Math.max(a.y, b.y);
		var x1 = Math.min(right(a), right(b)), y1 = Math.min(top(a), top(b));
		if (x1 <= x0 || y1 <= y0) return null;
		return { x: x0, y: y0, width: x1 - x0, height: y1 - y0 };
	}
	function area(r) { return r ? r.width * r.height : 0; }

	// Estimate one backing scale from the display holding the most drawable content.
	function windowScale(screens, frame) {
		var best = null, bestArea = -1;
		screens.forEach(function (s) {
			var a = area(intersect(s, frame));
			if (a > bestArea) { best = s; bestArea = a; }
		});
		return best ? best.scale : 1;
	}

	// a rectangle of the content in WoW's pixels, from the content's bottom-left (as the Windows Companion's
	// RectLua: x from the left, y from the bottom); edges rounded, so neighbours meet with no gap
	function pixelRect(r, content, scale) {
		var x0 = Math.round((r.x - content.x) * scale), y0 = Math.round((r.y - content.y) * scale);
		var x1 = Math.round((right(r) - content.x) * scale), y1 = Math.round((top(r) - content.y) * scale);
		return { x: x0, y: y0, width: x1 - x0, height: y1 - y0 };
	}

	function findScreen(screens, number) {
		for (var i = 0; i < screens.length; i++) if (screens[i].number === number) return screens[i];
		return null;
	}

	// screens: [{ number (1-based, as listed), id, name, x, y, width, height (points), scale }]
	// opts: { main, workspace (numbers), titleBar (points the window's title bar takes off its top; 0 if none) }
	function plan(screens, opts) {
		opts = opts || {};
		var main = findScreen(screens, opts.main), work = findScreen(screens, opts.workspace);
		if (!main) throw new Error("Pick the display WoW plays on (Mainhand).");
		if (!work) throw new Error("Pick the display for the workspace (Offhand).");
		if (main === work) throw new Error("Mainhand and the workspace must be two different displays.");
		var frame = union([main, work]);
		var titleBar = Math.max(0, Number(opts.titleBar) || 0);
		// the area WoW draws in: the window less its title bar, if it keeps one
		var content = { x: frame.x, y: frame.y, width: frame.width, height: frame.height - titleBar };
		var game = intersect(main, content), workspace = intersect(work, content);
		if (!game || !workspace) throw new Error("A display is entirely under the window's title bar.");
		var scale = opts.scale || windowScale(screens, content);
		var physicalWidth = Math.round(content.width * scale), physicalHeight = Math.round(content.height * scale);
		return {
			main: main, workspaceScreen: work, frame: frame, content: content, titleBar: titleBar, scale: scale,
			physicalWidth: physicalWidth, physicalHeight: physicalHeight,
			game: pixelRect(game, content, scale), workspace: pixelRect(workspace, content, scale),
			mixedScale: main.scale !== work.scale,
		};
	}

	function deviceName(screen) { return "MacDisplay" + screen.id; }
	function rectLua(r) {
		return "{ x = " + r.x + ", y = " + r.y + ", width = " + r.width + ", height = " + r.height + " }";
	}
	function scaleRecord(screen) {
		return "{ device = " + luaString(deviceName(screen)) + ", identity = "
			+ luaString((screen.name || "Display") + " #" + screen.id) + " }";
	}

	// the file, exactly as the Windows Companion writes schema 1 (CRLF; its line order and spacing)
	function topologyLua(p, generatedAt) {
		var fields = [
			"mode = " + luaString("DUAL_DISPLAY"),
			"physicalWidth = " + p.physicalWidth + ", physicalHeight = " + p.physicalHeight,
			"mainhandDevice = " + luaString(deviceName(p.main)),
			"selectedDevices = { " + luaString(deviceName(p.main)) + ", " + luaString(deviceName(p.workspaceScreen)) + " }",
			"game = " + rectLua(p.game),
			"workspace = " + rectLua(p.workspace),
			"workspaceProfileID = nil, workspaceProfileName = nil",
		].join(",\r\n  ");
		var panel = "panelScaleMetadata = { version = 1, game = " + scaleRecord(p.main)
			+ ", workspaces = { [\"workspace\"] = " + scaleRecord(p.workspaceScreen) + ", } }";
		return "-- Generated by Offhand Companion. Do not edit while the Companion is running.\r\n" +
			"OffhandCompanionTopology = {\r\n" +
			"  schema = 1, generatedAt = " + luaString(generatedAt) + ",\r\n" +
			"  companionVersion = " + luaString(VERSION) + ",\r\n" +
			"  " + fields + ",\r\n" +
			"  " + panel + ",\r\n" +
			"}\r\n";
	}

	// System Events places windows from the primary display's top-left, y down
	function toScreenTopLeft(r, primaryHeight) {
		return { x: Math.round(r.x), y: Math.round(primaryHeight - top(r)), width: Math.round(r.width), height: Math.round(r.height) };
	}

	function parseArgs(argv) {
		var a = { list: false, dryRun: false, restore: false, move: true, wow: DEFAULT_WOW, main: null, workspace: null,
			process: "World of Warcraft" };
		for (var i = 0; i < (argv || []).length; i++) {
			var k = String(argv[i]);
			if (k === "--list") a.list = true;
			else if (k === "--dry-run") a.dryRun = true;
			else if (k === "--restore") a.restore = true;
			else if (k === "--no-move") a.move = false;
			else if (k === "--wow") a.wow = String(argv[++i] || "");
			else if (k === "--main") a.main = parseInt(argv[++i], 10);
			else if (k === "--workspace") a.workspace = parseInt(argv[++i], 10);
			else if (k === "--process") a.process = String(argv[++i] || "");
			else throw new Error("Unknown option: " + k);
		}
		return a;
	}

	function describe(screen) {
		var px = Math.round(screen.width * screen.scale) + " x " + Math.round(screen.height * screen.scale);
		return screen.number + ": " + (screen.name || "Display") + "  " + px + " pixels"
			+ (screen.scale !== 1 ? " (Retina, " + screen.scale + "x)" : "")
			+ (screen.height > screen.width ? ", portrait" : "") + (screen.primary ? ", main display" : "");
	}

	return {
		VERSION: VERSION, DEFAULT_WOW: DEFAULT_WOW, INERT: INERT,
		luaString: luaString, union: union, intersect: intersect, windowScale: windowScale, pixelRect: pixelRect,
		plan: plan, topologyLua: topologyLua, toScreenTopLeft: toScreenTopLeft, parseArgs: parseArgs, describe: describe,
		deviceName: deviceName,
	};
})();

if (typeof module !== "undefined" && module.exports) module.exports = OffhandMac;

// ---------------------------------------------------------------------------------------------------------
// macOS (JavaScript for Automation): run by osascript only.

// run as the app (build-mac-app.sh) there's no terminal: its messages go in a dialog instead
function run(argv) {
	"use strict";
	var text = main(argv);
	ObjC.import("Foundation");
	var bundle = ObjC.unwrap($.NSBundle.mainBundle.bundlePath) || "";
	if (/\.app\/?$/.test(bundle)) {
		var app = Application.currentApplication();
		app.includeStandardAdditions = true;
		app.displayDialog(String(text), { withTitle: "Offhand Companion (by N4UX)", buttons: ["OK"], defaultButton: "OK" });
	}
	return text;
}

function main(argv) {
	"use strict";
	ObjC.import("AppKit");
	ObjC.import("Foundation");
	var M = OffhandMac;
	var app = Application.currentApplication();
	app.includeStandardAdditions = true;
	var out = [];
	function say(line) { out.push(line); }

	var args;
	try { args = M.parseArgs(argv); } catch (e) { return e.message; }

	// the displays, in points (Cocoa's coordinates), with their backing scale
	var list = $.NSScreen.screens, screens = [];
	for (var i = 0; i < list.count; i++) {
		var s = list.objectAtIndex(i), f = s.frame;
		var number = s.deviceDescription.objectForKey("NSScreenNumber");
		screens.push({
			number: i + 1, id: number ? number.unsignedIntValue : i + 1,
			name: s.localizedName ? ObjC.unwrap(s.localizedName) : "Display " + (i + 1),
			x: f.origin.x, y: f.origin.y, width: f.size.width, height: f.size.height,
			scale: s.backingScaleFactor, primary: f.origin.x === 0 && f.origin.y === 0,
		});
	}
	var primary = screens.filter(function (s) { return s.primary; })[0] || screens[0];

	if (args.list) {
		say("Displays:");
		screens.forEach(function (s) { say("  " + M.describe(s)); });
		return out.join("\n");
	}

	var core = args.wow.replace(/\/+$/, "") + "/Interface/AddOns/Offhand/Core";
	var target = core + "/CompanionTopology.lua";
	var fm = $.NSFileManager.defaultManager;
	if (!fm.fileExistsAtPath(core)) {
		return "Offhand isn't installed at " + core + ".\nInstall the addon, or pass your WoW Forever folder with --wow \"<path to _forever_>\".";
	}
	function write(text) {
		if (args.dryRun) { say("(dry run: nothing written)"); return true; }
		var ok = $(text).writeToFileAtomicallyEncodingError(target, true, 4, null);   // (4: NSUTF8StringEncoding)
		if (!ok) say("Couldn't write " + target + ". Check that this folder is writable.");
		return ok;
	}
	function wowWindow() {
		var se = Application("System Events");
		var procs = se.processes.whose({ name: { _contains: args.process } });
		if (procs.length === 0) return null;
		var wins = procs[0].windows;
		return wins.length > 0 ? wins[0] : null;
	}
	function place(rect) {
		var win;
		try { win = wowWindow(); } catch (e) {
			say("Couldn't reach System Events: allow your terminal app in System Settings > Privacy & Security > Accessibility, then run this again.");
			return false;
		}
		if (!win) { say("WoW isn't running (or has no window): start it in windowed mode, then run this again. The topology is written."); return false; }
		try {
			win.position = [rect.x, rect.y];
			win.size = [rect.width, rect.height];
			var p = win.position(), z = win.size();
			if (Math.abs(p[0] - rect.x) > 2 || Math.abs(p[1] - rect.y) > 2 || Math.abs(z[0] - rect.width) > 2 || Math.abs(z[1] - rect.height) > 2) {
				say("macOS placed WoW at " + p[0] + "," + p[1] + " size " + z[0] + "x" + z[1] + ", not where asked ("
					+ rect.x + "," + rect.y + " size " + rect.width + "x" + rect.height + ").");
				return false;
			}
			return true;
		} catch (e) {
			say("Couldn't move WoW's window: " + e.message + ". Allow your terminal app under Privacy & Security > Accessibility.");
			return false;
		}
	}

	if (args.restore) {
		if (write(M.INERT)) say("Topology put back to the addon's default (no span).");
		if (args.move && !args.dryRun && primary) {
			var v = primary;
			place(M.toScreenTopLeft({ x: v.x + v.width * 0.1, y: v.y + v.height * 0.1, width: v.width * 0.8, height: v.height * 0.8 }, primary.height));
		}
		say("In WoW: /reload.");
		return out.join("\n");
	}

	if ($.NSScreen.screensHaveSeparateSpaces) {
		say("macOS keeps every display a separate space, so no window can cover two displays.");
		say("Turn off System Settings > Desktop & Dock > \"Displays have separate Spaces\", log out and in, then run this again.");
		if (!args.dryRun) return out.join("\n");
	}
	if (screens.length < 2) return "Only one display is connected. Offhand's span needs two.";

	// which display is which: from the options, else asked
	var names = screens.map(function (s) { return M.describe(s); });
	function ask(prompt, exclude) {
		var items = names.filter(function (_, i) { return screens[i].number !== exclude; });
		var picked = app.chooseFromList(items, { withTitle: "Offhand", withPrompt: prompt });
		if (!picked) return null;
		return parseInt(String(picked[0]), 10);
	}
	var mainN = args.main || ask("Which display does WoW play on (Mainhand)?", null);
	if (!mainN) return "Cancelled.";
	var workN = args.workspace || ask("Which display is the workspace (Offhand)?", mainN);
	if (!workN) return "Cancelled.";

	// a standard window's title bar, in points (0 would be a borderless window)
	// (1: NSWindowStyleMaskTitled; JXA doesn't reliably bridge the enum's name)
	var probe = $.NSWindow.frameRectForContentRectStyleMask($.NSMakeRect(0, 0, 400, 400), 1);
	var titleBar = Math.max(0, probe.size.height - 400);

	var p;
	try { p = M.plan(screens, { main: mainN, workspace: workN, titleBar: titleBar }); } catch (e) { return e.message; }
	var lua = M.topologyLua(p, $.NSISO8601DateFormatter.alloc.init.stringFromDate($.NSDate.date).js);

	say("Mainhand: " + M.describe(p.main));
	say("Workspace: " + M.describe(p.workspaceScreen));
	say("WoW's window: " + Math.round(p.frame.width) + " x " + Math.round(p.frame.height) + " points; WoW draws "
		+ p.physicalWidth + " x " + p.physicalHeight + " pixels at " + p.scale + "x"
		+ (p.titleBar ? " (its title bar takes " + p.titleBar + " points off the top)" : "") + ".");
	if (p.mixedScale) say("Note: one display is Retina and the other isn't: WoW draws both at " + p.scale + "x, so one looks softer.");
	if (args.dryRun) say("\n" + lua.replace(/\r\n/g, "\n"));

	if (!write(lua)) return out.join("\n");
	if (!args.dryRun) say("Topology written: " + target);
	if (args.move && !args.dryRun) {
		if (place(M.toScreenTopLeft(p.frame, primary.height))) say("WoW's window now covers both displays.");
	}
	say("In WoW: /reload, then /offhand diag should say the topology is READY.");
	return out.join("\n");
}
