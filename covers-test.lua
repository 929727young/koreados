local base="/mnt/us/KIOS/BookArt/"
local a,b,c,d="/mnt/us/book/A/Same.epub","/mnt/us/book/B/Same.epub","/mnt/us/book/C/Same.epub","/mnt/us/book/D/Same.epub"
local first,second=base.."a1234.jpg",base.."b5678.png"
local used,freed,images,raw=0,0,0,0
package.loaded["ffi/blitbuffer"]={}
local function buffer(path,w,h,source)
    if source then raw=raw+1 else images=images+1 end
    return {path=path,getWidth=function()return w end,getHeight=function()return h end,free=function(self)
        assert(not self.freed,"double free");self.freed=true
        if source then raw=raw-1 else images=images-1;freed=freed+1 end
    end}
end
package.loaded["ui/renderimage"]={
    renderImageFile=function(_,path)
        used=used+1
        if path==base.."dead.jpg" then error("unreadable") end
        return buffer(path,418,630,true)
    end,
    scaleBlitBuffer=function(_,pic,w,h,release)
        assert(release==false and w>0 and h>0 and w<=102 and h<=134)
        return buffer(pic.path,w,h)
    end,
}
local last
local function noop()end
local page={paintRect=noop,paintBorder=noop,blitFrom=function(_,pic)assert(not pic.freed);last=pic.path end}
local covers=dofile("install/KIOS/reader-v4/covers91.lua")()
local paths={{Path=a,Cover=first},{Path=b,Cover=second},{Path=c,Cover=base.."dead.jpg"},{Path=d,Cover=base.."../private.png"}}
covers:set(paths)
local function draw(path,w,h)return covers:paint(page,path,80,150,w or 102,h or 134)end
assert(draw(a) and last==first);assert(draw(b) and last==second)
assert(draw(a) and used==2 and last==first)
assert(draw(a,64,92) and last==first and used==3)
assert(not draw(c) and not draw(c) and not draw(d) and not draw("Same.epub") and used==4)
for i=1,20 do assert(draw(a,40+i,68+i));assert(images<=9 and raw==0)end
covers:set{{Path=b,Cover=first}}
assert(images==0 and raw==0 and freed>9 and not draw(a) and draw(b) and last==first)
covers:clear();assert(images==0)
print("PASS excerpt cover exact paths, same titles, invalid artwork, thumbnail reuse, cache eviction and refresh")
