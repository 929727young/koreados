-- Return a conservative content box. Limit the cut on each side and keep a gutter.
return function(img)
    local w,h=img:getWidth(),img:getHeight()
    if w<200 or h<200 then return 0,0,w,h end
    local function edge(horizontal,reverse)
        local length,depth=horizontal and w or h,horizontal and h or w
        local limit=math.floor(depth*.22)
        for d=0,limit,2 do
            local n=reverse and depth-d-1 or d
            local dark=0
            for k=0,length-1,3 do
                local pixel=img:getPixel(horizontal and k or n,horizontal and n or k):getColor8().a
                if pixel<237 then
                    dark=dark+1
                    if dark>=2 then return math.max(0,d-12) end
                end
            end
        end
        return limit
    end
    local l,r,t,b=edge(false,false),edge(false,true),edge(true,false),edge(true,true)
    if l+r+t+b<18 or (l+r>=math.floor(w*.22)*2 and t+b>=math.floor(h*.22)*2) then return 0,0,w,h end
    return l,t,w-l-r,h-t-b
end
