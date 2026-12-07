"""Native profile palette and reachable parent/chapter help readers."""
import unittest
from test_runtime import Client

class RC2Design(unittest.TestCase):
    def test_profile_palette_and_selection_restore(self):
        c=Client();c.run('''local R=MortoizesRaidHelper;local E=ElvUI[1]
        E.media.backdropcolor={.2,.4,.6,.85};E.media.textcolor={.7,.6,.5}
        local frame=CreateFrame('Frame',nil,UIParent);R:Style(frame)
        local r,g,b,a=unpack(frame.bg);assert(r==.2 and g==.4 and b==.6 and a==.85)
        local button=R:Button(frame,'Test',0,0,100,function()end)
        R:ActiveButton(button,true);R:ActiveButton(button,false)
        r,g,b=unpack(button:GetFontString().color);assert(r==.7 and g==.6 and b==.5)
        ''')

    def test_help_parent_and_all_chapters_have_language_search_reader(self):
        c=Client();c.run('''local R=MortoizesRaidHelper
        for _,lang in ipairs({'huHU','enUS'})do assert(R.DocumentationLocale:SetSelection(lang));R.helpLanguage=lang
         local help=R:Options().args.help;assert(help.childGroups=='tree')
         local parent=help.args.content.args;assert(parent.language and parent.search and parent.reader and not parent.chapter)
         assert(#parent.reader.name()>30)
         for i,chapter in ipairs(R.helpChapters)do
          local leaf=help.args['chapter'..i];assert(leaf and leaf.name()==chapter[lang=='enUS'and 1 or 2])
          local args=leaf.args.content.args;assert(args.language and args.search and #args.reader.name()>30)
          assert(args.reader.name():find(chapter[lang=='enUS'and 1 or 2],1,true))
         end
         parent.search.set(nil,'not a matching help query');assert(#parent.reader.name()>0);parent.search.set(nil,'')
        end
        ''')

if __name__=='__main__':unittest.main()
