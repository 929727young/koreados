-- Offline separable Lanczos2 probe on a synthetic grayscale scan. Not installed.
jit.on()
local ffi=require("ffi")
local sin,pi,abs,floor,ceil=math.sin,math.pi,math.abs,math.floor,math.ceil
local function sinc(x)
    if abs(x)<1e-10 then return 1 end
    return sin(pi*x)/(pi*x)
end
local function axis(n,m)
    local scale=math.max(1,n/m)
    local taps=ceil(4*scale)
    local weights=ffi.new("float[?]",m*taps)
    local indexes=ffi.new("int[?]",m*taps)
    for x=0,m-1 do
        local c=(x+.5)*n/m-.5
        local base=ceil(c-2*scale)
        local total=0
        for j=0,taps-1 do
            local d=(base+j-c)/scale
            local k=x*taps+j
            indexes[k]=math.min(n-1,math.max(0,base+j))
            weights[k]=abs(d)<2 and sinc(d)*sinc(d/2) or 0
            total=total+weights[k]
        end
        for j=0,taps-1 do
            local k=x*taps+j
            weights[k]=weights[k]/total
        end
    end
    return taps,indexes,weights
end
local function scale(src,w,h,dst,dw,dh)
    local nx,ix,wx=axis(w,dw)
    local ny,iy,wy=axis(h,dh)
    local tmp=ffi.new("float[?]",dw*ny)
    local last=-1
    for y=0,dh-1 do
        local endrow=iy[(y+1)*ny-1]
        for v=last+1,endrow do
            local row=src+v*w
            local out=tmp+(v%ny)*dw
            for x=0,dw-1 do
                local value=0
                for k=x*nx,(x+1)*nx-1 do value=value+row[ix[k]]*wx[k] end
                out[x]=value
            end
        end
        last=endrow
        local row=dst+y*dw
        for x=0,dw-1 do
            local value=0
            for k=y*ny,(y+1)*ny-1 do value=value+tmp[(iy[k]%ny)*dw+x]*wy[k] end
            row[x]=math.min(255,math.max(0,floor(value+.5)))
        end
    end
end
local function probe(w,h,dw,dh)
    local src=ffi.new("uint8_t[?]",w*h)
    local dst=ffi.new("uint8_t[?]",dw*dh)
    for y=0,h-1 do
        for x=0,w-1 do src[y*w+x]=x%4<2 and 0 or 255 end
    end
    local times={}
    for n=1,5 do
        local t=os.clock()
        scale(src,w,h,dst,dw,dh)
        times[n]=(os.clock()-t)*1000
    end
    table.sort(times)
    local delta=0
    for x=64,dw-65 do delta=delta+abs(dst[x]-dst[x-1]) end
    print("Lanczos2",w,h,dw,dh,"desktop ms median",times[3],"delta",delta/(dw-128))
    ffi.fill(src,w*h,124)
    scale(src,w,h,dst,dw,dh)
    for i=0,dw*dh-1 do assert(dst[i]==124) end
end
probe(2144,2896,1072,1448)
probe(1800,2400,1272,1696)
