if arg[2]=='jit' then jit.on() end
-- Offline numerical fixtures only. No book data or device access.
local ffi=require("ffi")
local f=assert(io.open(arg[1] or "install/KIOS/reader-v4/comic69.lua","rb"))
local src=f:read("*a");f:close()
local code=assert(src:match("(local lut=.-)local function num%("))
local enhance=assert(loadstring("local ffi,BB=...\n"..code.."\nreturn enhanceBB"))(ffi,{TYPE_BB8=1})
local w,h=1272,1696
local stride=w+16
local b={data=ffi.new("uint8_t[?]",stride*(h+2)),stride=stride,
    getWidth=function()return w+2 end,getHeight=function()return h+2 end,getType=function()return 1 end}
local ptr=ffi.cast("uint8_t*",b.data)+stride+1
local function apply(q) enhance(b,1,1,w,h,q or "detail") end
local function init(v)
    ffi.fill(b.data,stride*(h+2),117)
    for y=0,h-1 do ffi.fill(ptr+y*stride,w,v) end
end
local function checkPadding()
    for y=0,h-1 do
        assert(ptr[y*stride-1]==117 and ptr[y*stride+w]==117)
    end
    assert(b.data[1]==117 and ptr[h*stride]==117)
end
init(140)
apply()
assert(ptr[100*stride+66]==140)
checkPadding()
init(240)
for y=0,h-1 do
    for x=0,w-1 do ptr[y*stride+x]=(x+y)%2==0 and 70 or 190 end
end
local before=ffi.string(b.data,stride*(h+2))
apply()
assert(before==ffi.string(b.data,stride*(h+2)),"periodic dots changed")
init(248)
for y=0,h-1 do ptr[y*stride+10]=120;ffi.fill(ptr+y*stride+300,48,0) end
ffi.fill(ptr+100*stride,w,120)
for x=20,100,2 do
    for y=0,h-1 do ptr[y*stride+x]=120 end
end
apply()
assert(ptr[50*stride+10]==110 and ptr[100*stride+200]==110)
assert(ptr[50*stride+50]==120)
print("PASS isolated vertical and horizontal strokes, periodic lines")
init(248)
for y=0,h-1 do
    for x=0,w-1,12 do
        local p=ptr+y*stride+x
        p[3],p[4],p[5],p[6],p[7]=200,90,25,90,200
    end
end
local baseline=ffi.string(b.data,stride*(h+2))
local function bench(mode)
    local times={}
    for i=1,7 do
        ffi.copy(b.data,baseline,#baseline)
        local start=os.clock()
        apply(mode)
        times[i]=(os.clock()-start)*1000
    end
    table.sort(times)
    print(mode,"desktop ms median",times[4])
    checkPadding()
end
bench("on")
bench("detail")
local row=ptr+stride*50
assert(row[3]>200 and row[4]<90 and row[5]==15 and row[7]==row[3] and row[6]==row[4])
print("edge delta 110 ->",row[3]-row[4])
init(246)
for y=0,h-1 do ffi.fill(ptr+y*stride,100,120) end
apply()
assert(row[50]<120 and row[50]>110 and row[101]>240)
print("PASS padded grayscale, flat tone, halftone, soft ink, light scan gamma",jit.status())
