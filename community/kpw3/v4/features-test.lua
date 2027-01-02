local root=arg[1].."/"
local state,face,weight,gamma=0
local function noop() end
local doc={
 setIntProperty=function(_,k,v)if k=="font.face.base.weight" then weight=v end end,
 setStringProperty=function(_,k,v)if k=="font.face.default" then assert(state==1);face=v end end,
 setFontSize=function(_,n)assert(state==1 and n==48)end,
 setHeaderInfo=noop,setVisiblePageCount=noop,setStyleSheet=noop,
 loadDocument=function() assert(state==0); state=1;return true end,
 renderDocument=function()assert(state==1);state=2 end
}
local filenames={Regular="Normal.ttf",["???"]="bad.otf"}
package.loaded.setupkoenv={}
package.loaded["ffi/blitbuffer"]={}
package.loaded["libs/libkoreader-lfs"]={
 dir=function()return next,{["Normal.ttf"]=true,["bad.otf"]=true} end,
 attributes=function(p,k)if k=="mode" then return "file" end; return {size=42,modification=42} end}
package.loaded["libs/libkoreader-cre"]={
 registerFont=function() return true end,
 getFontFaces=function()return {"Regular","???"}end,
 getFontFaceFilenameAndFaceIndex=function(n)return "./fonts/"..filenames[n] end,
 newDocView=function()return doc end,
 setAsPreferredFontWithBias=function(f,v)assert(v==1921);face=f end,
 setGammaIndex=function(v)gamma=v end}
local raw=io.open
io.open=function(p,m)if p:find("^/mnt/us") then return nil end;return raw(p,m)end
local e=dofile(root.."engine.lua")
assert(#e.list_fonts()==1 and e.list_fonts()[1].face=="Regular")
e.open("example.epub",{size=48,font="Regular",weight=.5,contrast=12})
assert(state==2 and face=="Regular" and gamma==43 and weight==450)
local shot=dofile(root.."shot65.lua")
assert(shot.twoFingerHold{ges="two_finger_hold",span=1800,pos={x=635,y=849}})
assert(not shot.twoFingerHold{ges="two_finger_hold",span=1200,pos={x=635,y=849}})
local png=shot.pngFromRaw("\0\255\127\0\0\255",2,2)
assert(png:sub(1,8)=="\137PNG\r\n\26\n")
print("PASS font scan/filter and order, weight, gamma, dual hold, screenshot PNG")
