"""Reviewed HU terminology and bounded, addon-owned button captions (Lua 5.1)."""
import unittest
from test_localization import runtime

CASES = []
ALIASES = []
HAS_BUTTON_LAYOUT = True

def client():
    v=runtime('huHU')
    if v.globals().L is None:v.globals().L=v.globals().A.Locale
    return v

class TerminologyLayoutTests(unittest.TestCase):
    def test_game_terms_ignore_obsolete_inline_hungarian(self):
        v=client()
        for i,term in enumerate(('Guild','Main','Alt','Class','Spec','Spell','Talent','Glyph','Quest','Loot','Cooldown','Premade','Healer','Tank','Strength','Armor Penetration')):
            with self.subTest(case=i):
                v.globals().term=term
                self.assertEqual(v.eval('L:Text(term,"Elavult magyarítás")'),term)

    def test_unreviewed_manual_text_and_non_hungarian_locale_keep_their_contract(self):
        v=client();g=v.globals()
        self.assertEqual(v.eval('L:Text("Uncatalogued local caption","Egyedi felirat")'),'Egyedi felirat')
        for i,(english,_) in enumerate(CASES):
            with self.subTest(case=i):
                g.english=english
                for code in ('enUS','deDE','frFR','ruRU','zhCN'):
                    g.code=code
                    self.assertEqual(v.eval('L:Text(english,"obsolete translation",code)'),v.eval('L:TextID(L.englishIndex[english],code)'))
        self.assertEqual(v.eval('GetLocale()'),'huHU')

    def layout(self):
        v=client()
        self.assertIsNotNone(v.globals().L.FitButton,'Caption layout API must exist')
        v.execute('''
        function widget(width)
         local b={width=width,scripts={}}
         local f={points={},text="Very long Hungarian caption",font="profile font",size=15,wrap=true}
         function f:ClearAllPoints()self.points={}end
         function f:SetPoint(point,parent,relative,x,y)self.points[point]={parent=parent,x=x,y=y}end
         function f:SetWordWrap(value)self.wrap=value end
         function f:SetNonSpaceWrap(value)self.nonspace=value end
         function f:SetJustifyV(value)self.vertical=value end
         function f:GetText()return self.text end
         function f:GetStringWidth()return #self.text*8 end
         function f:GetWidth()
          local left=self.points.LEFT;local right=self.points.RIGHT
          if left and right then return right.parent.width+right.x-left.x end
          return #self.text*8
         end
         function b:GetFontString()return f end
         function b:GetScript(event)return self.scripts[event]end
         function b:SetScript(event,handler)self.scripts[event]=handler end
         function b:IsProtected()return self.protected end
         b.label=f;return b
        end
        GameTooltip={visible=false}
        function GameTooltip:SetOwner(owner)self.owner=owner end
        function GameTooltip:GetOwner()return self.owner end
        function GameTooltip:SetText(text)self.text=text end
        function GameTooltip:Show()self.visible=true end
        function GameTooltip:Hide()self.visible=false end
        ''')
        return v

    def test_caption_bounds_follow_resize_without_changing_text_or_profile_font(self):
        v=self.layout();v.execute('b=widget(100);L:FitButton(b)')
        self.assertEqual(v.eval('b.label:GetWidth()'),92)
        v.execute('b.width=52')
        self.assertEqual(v.eval('b.label:GetWidth()'),44)
        self.assertEqual(v.eval('b.label.text'),'Very long Hungarian caption')
        self.assertEqual(v.eval('b.label.font'),'profile font')
        self.assertEqual(v.eval('b.label.size'),15)
        self.assertFalse(v.eval('b.label.wrap'));self.assertFalse(v.eval('b.label.nonspace'))
        v.execute('b.width=400')
        self.assertEqual(v.eval('b.label:GetWidth()'),392)

    def test_clipped_caption_tooltip_preserves_existing_handlers_and_owner(self):
        v=self.layout();v.execute('b=widget(80);L:FitButton(b);b.scripts.OnEnter(b)')
        self.assertTrue(v.eval('GameTooltip.visible'))
        self.assertEqual(v.eval('GameTooltip.text'),'Very long Hungarian caption')
        v.execute('other={};GameTooltip.owner=other;b.scripts.OnLeave(b)')
        self.assertTrue(v.eval('GameTooltip.visible'))
        v.execute('GameTooltip.owner=b;b.scripts.OnLeave(b)')
        self.assertFalse(v.eval('GameTooltip.visible'))
        v.execute('b.width=400;b.scripts.OnEnter(b)')
        self.assertFalse(v.eval('GameTooltip.visible'))
        v.execute('''
        b.scripts.OnEnter=nil;b.scripts.OnLeave=nil
        L:FitButton(b);enter=b.scripts.OnEnter;leave=b.scripts.OnLeave
        L:FitButton(b)
        assert(b.scripts.OnEnter==enter and b.scripts.OnLeave==leave)
        c=widget(80);handler=function()end;c.scripts.OnEnter=handler
        L:FitButton(c);assert(c.scripts.OnEnter==handler and c.scripts.OnLeave==nil)
        ''')

    def test_protected_and_label_free_buttons_are_untouched(self):
        v=self.layout();v.execute('''
        b=widget(80);b.protected=true;L:FitButton(b)
        assert(next(b.label.points)==nil and next(b.scripts)==nil and b.label.wrap)
        c={GetFontString=function()end};L:FitButton(c);L:FitButton(nil)
        ''')

if __name__=='__main__':unittest.main()
