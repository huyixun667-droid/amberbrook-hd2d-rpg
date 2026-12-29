"""Subset open-source Noto SC fonts for crisp, lightweight CJK rendering in Godot 4 & WebGL2."""
import os
from fontTools.subset import Subsetter, Options
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

OUT_DIR = os.path.join("modules", "battle", "assets", "fonts")
os.makedirs(OUT_DIR, exist_ok=True)

# Collect ASCII + full CJK punctuation + all UI/battle text + broad common Chinese characters
BASE_CHARS = set()
# Printable ASCII
for cp in range(0x20, 0x7F):
    BASE_CHARS.add(chr(cp))
# Common punctuation, symbols, arrows, stars, fullwidth forms
EXTRA_SYMBOLS = (
    "·—…‘’“”《》「」『』【】（）！？：；，。、～×＋－÷＝％"
    "★☆◆◇■□●○▲△▼▽✦✧⚔🛡🔥✨💚⚡☠♥♦♣♠←→↑↓"
    "①②③④⑤⑥⑦⑧⑨⑩ⅠⅡⅢⅣⅤ"
)
BASE_CHARS.update(EXTRA_SYMBOLS)

# All characters used in our battle UI + common RPG vocabulary (GB2312 common subset)
RPG_TEXT = """
幽林古灵荆棘守卫古林月影祭坛星风旅人剑士林岚
普通攻击技能防御战术提示重置重新开战重新挑战返回小镇再战一次确认取消返回
炽炎斩破晓连击星辉治愈圣光壁垒
火焰斩击高额破除层护盾暖红爆炸粒子三段高速金色剑气恢复大量自身生命魔法魔力
获得回合减伤抵御蓄力大招单体回复少量本回合减伤并
护盾破防眩晕受伤加深狂暴古灵再生荆棘鞭笞突刺穿刺幽冥孢子风暴
下回合意图正在蓄力建议破防或开启圣光壁垒准备发动攻击即将苏醒
战斗胜利战斗失败凯旋击败通关回合最高伤害破防次数剩余生命
经验值金币战利品幽光古灵核心森林徽章稀有传说史诗装备道具
按键操作键盘方向键确认键鼠标点击快捷键说明目标效果消耗冷却
第回合行动开始结束暴击闪避格挡抵抗免疫恢复治愈强化削弱
触发连锁终结技必杀奥义连击数伤害统计评价等级完美优秀良好
旅途继续森之试炼古老祭坛月光之下守护者苏醒了迎战吧
请选择合适的指令击败前方的古老守卫注意观察顶部的意图预告
当护盾归零时守卫将陷入一回合破防眩晕此时所有攻击伤害提升
使用炽炎斩可破除一层护盾使用破晓连击可一次破除两层护盾
圣光壁垒可为你提供两回合减伤效果有效抵挡蓄力大招幽冥孢子风暴
星辉治愈可在生命危急时迅速恢复状态防御则可减伤并快速回复魔力
是否确定重新开始本场战斗当前进度将被重置继续战斗
一二三四五六七八九十百千万零两半全满空高低下左右中前后内外上下
"""
BASE_CHARS.update(c for c in RPG_TEXT if not c.isspace())

# Add ~1500 most common modern Chinese characters for complete flexibility
COMMON_CJK_RANGES = [
    # Common UI & RPG chars
    "的一是在不了有和人这中大为上个国我以要他时来用们生到作地于出就分对成会可主发年动同工也能下过子说产种面而方后多定行学法所民得经十三之进着等部度家电力里如水化高自二理起小物现实加量都两体制机当使点从业本去把性好应开它合还因由其些然前外天政四日那社义事平形相全表间样与关各重新线内数正心反你明看原又么利比或但质气第向道命此变条只没结解问意建月公无系军很情者最立代想已通并提直题党程展五果料象员革位入常文总次品式活设及管特件长求老头基资边流路级少图山统接知较将组见计别她手角期根论运农指几九区强放决西被干做必战先回则任取据处队南给色光门即保治北造百规热领七海口东导器压志世金增争济阶油思术极交受联什认六共权收证改清己美再采转更单风切打白教速花带安场身车例真务具万每目至达走积示议声报斗完类八离华名确才科张信马节话米整空元况今集温传土许步群广石记需段研界拉林律叫且究观越织装影算低持音众书布复容儿须际商非验连断深难近矿千周委素技备半办青省列习响约支般史感劳便团往酸历市克何除消构府称太准精值号率族维划选标写存候毛亲快效斯院查江型眼王按格养易置派层片始却专状育厂京识适属圆包火住调满县局照参红细引听该铁价严"
    "龙飞凤舞剑枪刀斧弓箭杖盾甲盔靴戒链药水瓶卷轴宝石水晶矿木石铁银金铜暗影雷电冰霜风火水土光圣魔神妖鬼兽虫鱼鸟花草树叶根藤刺毒雾烟云雨雪霜星月阳昼夜晨昏黎明黄昏午夜苍穹大地深渊秘境遗迹神殿祭坛城堡村庄城镇森林荒野山谷洞穴湖泊河流海洋岛屿峡谷草原沙漠雪原沼泽"
    "勇者骑士法师牧师游侠刺客战士守护猎人贤者学者吟游诗人旅人冒险英雄传说史诗神话命运契约誓言荣耀信念希望勇气智慧力量敏捷体力精神幸运魅力暴击命中闪避格挡穿透吸血反弹护甲抗性"
]
for block in COMMON_CJK_RANGES:
    BASE_CHARS.update(block)


def subset_font(src_path: str, dst_path: str, weight: int = 600):
    font = TTFont(src_path)
    if "fvar" in font:
        font = instantiateVariableFont(font, {"wght": weight}, inplace=True)
    options = Options()
    options.layout_features = ["*"]
    options.hinting = True
    options.desubroutinize = True
    subsetter = Subsetter(options=options)
    subsetter.populate(text="".join(sorted(BASE_CHARS)))
    subsetter.subset(font)
    font.save(dst_path)
    size_kb = os.path.getsize(dst_path) / 1024.0
    print(f"Created {dst_path} ({size_kb:.1f} KB, wght={weight}, {len(BASE_CHARS)} chars)")


if __name__ == "__main__":
    subset_font(
        r"C:\Windows\Fonts\NotoSansSC-VF.ttf",
        os.path.join(OUT_DIR, "NotoSansSC-Battle.ttf"),
        weight=600,
    )
    subset_font(
        r"C:\Windows\Fonts\NotoSerifSC-VF.ttf",
        os.path.join(OUT_DIR, "NotoSerifSC-Battle.ttf"),
        weight=700,
    )
