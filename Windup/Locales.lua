local ADDON, W = ...

-- Languages. Windup's text is written in English, and W.T(text) gives the translation for the
-- language in use, or the English when there is none. The language follows the game client
-- until the player picks one in the options (WindupDB.language, shared by every character).
-- A change of language takes effect after a reload, since the options page is built once.

local zhCN = {
  -- options: language
  ["Language"] = "语言",
  ["Automatic (game language)"] = "自动（跟随游戏语言）",
  ["Reload the interface now to switch the language?"] = "现在重载界面以切换语言吗？",

  -- options: profile
  ["Profile"] = "配置文件",
  ["All your characters share the Default profile. Give a character its own to set it up differently."] =
    "所有角色共用“默认”配置文件。为某个角色单独创建配置文件，即可对它进行不同的设置。",
  ["This character uses"] = "本角色使用",
  ["Default"] = "默认",
  ["New profile for this character"] = "为本角色新建配置文件",
  ["Delete this profile"] = "删除此配置文件",
  ["this character now has its own profile, copied from the one it was using."] =
    "本角色现在拥有自己的配置文件，内容复制自它之前使用的配置文件。",
  ['Delete the Windup profile "%s"? Characters using it go back to Default.'] =
    "删除 Windup 配置文件“%s”？使用它的角色将改回“默认”配置文件。",

  -- options: position
  ["Position"] = "位置",
  ["Lock the bars"] = "锁定计时条",
  ["Unlocked, the bars show a sample and can be dragged. Lock them when they're in place."] =
    "解锁时，计时条会显示示例并可拖动。放好位置后请锁定。",
  ["Show the minimap button"] = "显示小地图按钮",

  -- options: appearance
  ["Appearance"] = "外观",
  ["Skin"] = "皮肤",
  ["Font"] = "字体",
  ["Classic"] = "经典",
  ["Flat"] = "扁平",
  ["Class colour"] = "职业颜色",
  ["EllesmereUI style"] = "EllesmereUI 风格",
  ["DaylightUI style"] = "DaylightUI 风格",
  ["Friz Quadrata (the game's)"] = "Friz Quadrata（游戏默认）",

  -- options: size
  ["Size"] = "尺寸",
  ["Width"] = "宽度",
  ["Cast bar height"] = "施法条高度",
  ["Swing bar thickness"] = "平砍条粗细",

  -- options: cast bar
  ["Cast bar"] = "施法条",
  ["Show the spell icon"] = "显示法术图标",
  ["Cast time position"] = "施法时间位置",
  ["Right"] = "右侧",
  ["Centre"] = "居中",
  ["Left"] = "左侧",
  ["Cast time format"] = "施法时间格式",
  ["Time left (0.8)"] = "剩余时间（0.8）",
  ["Mark the spell queue window"] = "标记法术队列窗口",
  ["A band at the end of the cast bar. A spell pressed once the bar is inside it is queued and goes off the moment the cast ends. Its length is the game's spell queue setting, 400ms by default."] =
    "施法条末端的一段区域。施法进度进入该区域后按下的法术会进入队列，并在当前施法结束的瞬间释放。其长度取决于游戏的法术队列设置，默认为 400 毫秒。",
  ["Queue marker colour"] = "队列标记颜色",
  ["Dark (subtle)"] = "深色（低调）",
  ["Gold"] = "金色",
  ["Red"] = "红色",
  ["White"] = "白色",
  ["Green"] = "绿色",
  ["Blue"] = "蓝色",
  ["Hide the game's own cast bar"] = "隐藏游戏自带的施法条",
  ["Turning this off takes effect after a /reload."] = "关闭此项需要 /reload 后才会生效。",

  -- options: swing timer
  ["Swing timer"] = "平砍计时",
  ["Show the swing bar"] = "显示平砍条",
  ["In combat"] = "战斗中",
  ["Always"] = "总是",
  ["Only while swinging"] = "仅在攻击时",
  ["Swing bar position"] = "平砍条位置",
  ["Below the cast bar"] = "施法条下方",
  ["Above the cast bar"] = "施法条上方",
  ["Change colour while an attack is queued"] = "攻击排队时改变颜色",
  ["Heroic Strike, Cleave, Maul or Raptor Strike waiting for your next swing turns the bar yellow (purple in the EllesmereUI and DaylightUI skins)."] =
    "英勇打击、顺劈斩、槌击或猛禽一击等待下一次平砍时，平砍条会变为黄色（在 EllesmereUI 和 DaylightUI 皮肤中为紫色）。",
  ["Turn red when the target is out of range"] = "目标超出范围时变红",
  ["The swing bar goes red while your target is out of reach: too far away, or too close for a bow or gun."] =
    "目标超出攻击范围时，平砍条会变红：距离太远，或者对于弓和枪来说距离太近。",
  ["Off-hand bar"] = "副手平砍条",
  ["A second thin bar under the first, for dual wielding. It only appears once your off-hand weapon has swung."] =
    "双持时在第一条下方显示的第二条细条。副手武器攻击过一次后才会出现。",

  -- options: resource bar
  ["Resource bar"] = "资源条",
  ["Show mana, rage or energy above the cast bar"] = "在施法条上方显示法力值、怒气或能量",
  ["Resource bar height"] = "资源条高度",
  ["Show the current amount"] = "显示当前数值",
  ["Show the maximum"] = "显示最大值",
  ["With both on, the bar reads 120 / 160."] = "两项都开启时，显示为 120 / 160。",
  ["Show the percentage"] = "显示百分比",
  ["On the right of the bar. The bar is drawn at least 11 px tall while it shows any text."] =
    "显示在条的右侧。显示任何文字时，条的高度至少为 11 像素。",
  ["Show what the spell you're casting will cost"] = "显示正在施放的法术的消耗",
  ["The part of the bar the cast will use up is lightened until it finishes."] =
    "施法完成前，条上将被消耗的部分会以浅色显示。",

  -- options: health bar
  ["Health bar"] = "生命条",
  ["Show your health above the resource bar"] = "在资源条上方显示你的生命值",
  ["Health bar height"] = "生命条高度",
  ["Health bar colour"] = "生命条颜色",
  ["Bright green"] = "亮绿色",
  ["Dark green"] = "深绿色",
  ["Blizzard green"] = "暴雪绿",
  ["Show incoming heals"] = "显示即将到来的治疗",
  ["A green stretch past the end of your health: the heals on their way to you."] =
    "生命值末端之后的一段绿色区域：即将对你生效的治疗。",
  ["Show shields"] = "显示护盾",
  ["A striped stretch after your health for shields such as Power Word: Shield. A shield bigger than the health you're missing is drawn over your health instead, from the right end, marked by a thin line."] =
    "生命值之后的一段条纹区域，表示真言术：盾等护盾。护盾大于已损失的生命值时，会改为从右端覆盖在生命值上显示，并以一条细线标记。",
  ["Show the amount"] = "显示数值",
  ["Current and maximum health, as 540 / 600."] = "当前和最大生命值，显示为 540 / 600。",

  -- options: combo points
  ["Combo points"] = "连击点",
  ["Show combo points above the bars"] = "在计时条上方显示连击点",
  ["Only appears on a rogue, or a druid in cat form."] = "仅在潜行者或猎豹形态的德鲁伊身上显示。",
  ["Combo point height"] = "连击点高度",

  ["Reset this profile to defaults"] = "将此配置文件恢复默认",
  ["the game's options window isn't available. Type /windup help for the commands."] =
    "游戏的设置窗口不可用。输入 /windup help 查看命令。",
  ["the options can't open during combat."] = "战斗中无法打开设置。",

  -- the notice above the bars while they're unlocked
  ["|cffffd100Windup is unlocked.|r Drag to move, then lock it."] = "|cffffd100Windup 已解锁。|r拖动以移动，然后锁定。",
  ["Lock"] = "锁定",
  ["Options"] = "设置",
  ["locked. /windup unlock to move the bars again."] = "已锁定。输入 /windup unlock 可再次移动计时条。",

  -- the minimap button
  ["Left-click: options"] = "左键：设置",
  ["Right-click: unlock the bars"] = "右键：解锁计时条",
  ["Right-click: lock the bars"] = "右键：锁定计时条",
  ["Drag: move this button"] = "拖动：移动此按钮",
  ["locked."] = "已锁定。",
  ["unlocked: drag the bars into place, then lock them."] = "已解锁：将计时条拖到合适位置，然后锁定。",

  -- chat
  ["the bars are unlocked: drag them into place, then click Lock above them."] =
    "计时条已解锁：将它们拖到合适位置，然后点击上方的“锁定”。",
  ["unlocked: drag the bars, then /windup lock."] = "已解锁：拖动计时条，然后输入 /windup lock。",
  ["settings reset."] = "设置已重置。",
  ["commands:"] = "命令：",
  ["  /windup          - open the options"] = "  /windup          - 打开设置",
  ["  /windup unlock   - show the bars so they can be dragged"] = "  /windup unlock   - 显示计时条以便拖动",
  ["  /windup lock     - lock them in place"] = "  /windup lock     - 锁定计时条位置",
  ["  /windup reset    - back to the default settings"] = "  /windup reset    - 恢复默认设置",
}

local TRANSLATIONS = { zhCN = zhCN }

-- The choices in the options. The two languages are written in themselves, so either can be
-- found whichever one the page is in.
W.LANGUAGE_CHOICES = {
  { "AUTO", "Automatic (game language)" },
  { "enUS", "English" },
  { "zhCN", "简体中文" },
}

-- The language for a saved choice: a picked one, else the client's when Windup has it, else English.
local function Resolve(choice)
  if choice == "enUS" or TRANSLATIONS[choice] then return choice end
  local client = GetLocale()
  return TRANSLATIONS[client] and client or "enUS"
end

W.language = Resolve(nil)
local active = TRANSLATIONS[W.language]

function W.T(text)
  return active and text and active[text] or text
end

-- the player's own choice, once the saved settings are in
W.OnEvent("ADDON_LOADED", function(name)
  if name ~= ADDON then return end
  W.language = Resolve(WindupDB and WindupDB.language)
  active = TRANSLATIONS[W.language]
end)
