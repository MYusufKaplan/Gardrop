// Offline turntable and puppetry for Ask Ruella. Coordinates are pixels in the
// reference camera, z points towards the lens. The rest pose projects 1:1.
// Based on the UV-registered triangle renderer in Dyt. Tabak's acting.cpp.
#pragma once
#include <algorithm>
#include <cctype>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <functional>
#include <map>
#include <sstream>
#include <stdexcept>
#include <string>
#include <utility>
#include <vector>

namespace studio {
using std::min, std::max, std::clamp, std::vector, std::string, std::abs;
constexpr float pi = 3.14159265f;
inline float sq(float x) { return x*x; }
inline float ease(float from, float to, float x) {
    float u = clamp((x-from)/(to-from), 0.f, 1.f);
    return u*u*(3-2*u);
}
inline float beat(float x, float a, float b, float c, float d) {
    return ease(a,b,x) - ease(c,d,x);
}
inline float blink(float t, float start) {
    return beat(t, start, start+.081f, start+.13f, start+.24f);
}
struct V {
    float x=0, y=0, z=0;
    V operator+(V v) const { return {x+v.x,y+v.y,z+v.z}; }
    V operator-(V v) const { return {x-v.x,y-v.y,z-v.z}; }
    V operator*(float k) const { return {x*k,y*k,z*k}; }
    float r2(float w, float h) const { return sq(x/w)+sq(y/h); }
};
V mix(V a,V b,float u) { return a+(b-a)*u; }

struct Joint {
    V origin, x,y,z;
    Joint(V pivot={},float pitch=0,float yaw=0,float roll=0):origin(pivot) {
        float c=cosf(pitch), s=sinf(pitch), a=cosf(yaw), b=sinf(yaw), u=cosf(roll), v=sinf(roll);
        x={u*a,v*a,-b};
        y={u*b*s-v*c,v*b*s+u*c,a*s};
        z={u*b*c+v*s,v*b*c-u*s,a*c};
    }
    V operator()(V p) const {
        V q=p-origin;
        return origin+x*q.x+y*q.y+z*q.z;
    }
};
struct Pixel { unsigned char r,g,b; };
V rgb(Pixel c) { return {float(c.r),float(c.g),float(c.b)}; }
Pixel pack(V c) {
    auto byte=[](float f){ return (unsigned char)clamp(f+.5f,0.f,255.f); };
    return {byte(c.x),byte(c.y),byte(c.z)};
}
using Image = vector<Pixel>;
int W=1672, H=940;
int at(int x,int y) { return y*W+x; }
Image readImage() {
    Image im(W*H);
    if (fread(im.data(),sizeof(Pixel),im.size(),stdin)!=im.size())
        throw std::runtime_error("incomplete RGB input");
    return im;
}
V project(V uv,V q) {
    V center={W*.5f,H*.5f};
    return center+(q-center)*(2100/(2100+uv.z-q.z));
}

// Small subset of absolute SVG path syntax. Keep narrow curls and hanging
// hooks intact with analytic x coverage and 4 samples down each scanline.
struct Matte {
    vector<float> a = vector<float>(W*H);
    int left=W, right=0, top=H, bottom=0;
    void path(const string &spec, bool cut=false, float offset=0) {
        std::istringstream in(spec);
        vector<V> outline;
        char op='M';
        V p;
        auto point=[&](){
            V v;
            if (!(in>>v.x>>v.y)) throw std::runtime_error("invalid contour "+spec);
            return v+V{offset,0};
        };
        while (in>>std::ws && in.peek()!=EOF) {
            if (std::isalpha(in.peek())) in>>op;
            if(op=='Z') break;
            if(op=='M'||op=='L') outline.push_back(p=point());
            else if(op=='Q'||op=='C') {
                V c=point(), d=point(), end=op=='C'?point():d;
                for(int i=1;i<=16;i++) {
                    float t=i/16.f;
                    V mid=mix(c,d,t), l=mix(mix(p,c,t),mid,t);
                    outline.push_back(op=='Q'?l:mix(l,mix(mid,mix(d,end,t),t),t));
                }
                p=end;
            } else throw std::runtime_error("unsupported command");
        }
        int y0=H, y1=0;
        for (auto q: outline) {
            y0=min(y0,int(q.y)-2); y1=max(y1,int(q.y)+2);
            left=max(0,min(left,int(q.x)-2)); right=min(W-1,max(right,int(q.x)+2));
        }
        top=max(0,min(top,y0)); bottom=min(H-1,max(bottom,y1));
        vector<float> xs;
        for(int j=max(0,y0);j<=min(H-1,y1);j++) for(int s=0;s<4;s++) {
            float y=j+s*.25f-.375f;
            xs.clear();
            V u=outline.back();
            for(auto v:outline) {
                if ((u.y>y)!=(v.y>y)) xs.push_back(u.x+(v.x-u.x)*(y-u.y)/(v.y-u.y));
                u=v;
            }
            std::sort(xs.begin(),xs.end());
            for(size_t i=1;i<xs.size();i+=2) {
                float lo=xs[i-1], hi=xs[i];
                for(int x=max(0,(int)lo);x<W && x<=hi+1;x++) {
                    float &v=a[at(x,j)];
                    v=clamp(v+(cut?-.25f:.25f)*max(0.f,min(hi,x+.5f)-max(lo,x-.5f)),0.f,1.f);
                }
            }
        }
    }
};

struct Camera {
    float zoom=1, left=0, top=0;
    V operator()(V p) const { return p*zoom+V{left,top}; }
};
struct Frame {
    Image pixels;
    Camera camera;
    int width, height, clipL=0, clipR;
    explicit Frame(const Image &set,bool portrait=false,Camera lens={}):
        pixels(set),camera(lens),width(portrait?H:W),height(portrait?W:H),clipR(width-1) {}

    void shadow(V center,float rx,float ry,float opacity) {
        for(int y=max(0,int(center.y-ry));y<min(height,int(center.y+ry+1));y++)
            for(int x=max(0,int(center.x-rx));x<min(width,int(center.x+rx+1));x++) {
                float w=max(0.f,1-(V{float(x),float(y)}-center).r2(rx,ry));
                auto &c=pixels[y*width+x];
                c=pack(rgb(c)*(1-w*w*opacity));
            }
    }
    // Project an articulated surface. Painter's order is explicit per shot.
    // UV coordinates at the edges are inclusive to avoid seams at the frame.
    template<class Pose>
    void draw(const Image &tex,const Matte &matte,Pose pose,float light=1,int step=4,float opacity=1) {
        const auto &alpha=matte.a;
        int nx=(matte.right-matte.left+step-1)/step;
        vector<V> row(nx+1),prev(nx+1);
        for(int v=matte.top;v<matte.bottom+step;v+=step) {
            for(int i=0;i<=nx;i++) {
                int u=matte.left+i*step;
                row[i]=camera(pose(float(u),float(v)));
                if(!i || v==matte.top) continue;
                int x0=u-step, y0=v-step;
                if (!alpha[at(x0,y0)] && !alpha[at(min(u,W-1),y0)] &&
                    !alpha[at(x0,min(v,H-1))] && !alpha[at(min(u,W-1),min(v,H-1))] &&
                    !alpha[at(min(x0+step/2,W-1),min(y0+step/2,H-1))]) continue;
                auto triangle=[&](V a,V b,V c,int U,int V0,int span) {
                    int l=max(clipL,int(ceilf(min({a.x,b.x,c.x}))));
                    int r=min(clipR,int(floorf(max({a.x,b.x,c.x}))));
                    int t=max(0,int(ceilf(min({a.y,b.y,c.y}))));
                    int bottom=min(height-1,int(floorf(max({a.y,b.y,c.y}))));
                    b=b-a; c=c-a;
                    float det=b.x*c.y-b.y*c.x;
                    if (det<.001f) return;
                    for(int j=t;j<=bottom;++j) for(int k=l;k<=r;++k) {
                        float s=((k-a.x)*c.y-(j-a.y)*c.x)/det;
                        float f=((j-a.y)*b.x-(k-a.x)*b.y)/det;
                        if (s<-.00001f || f<-.00001f || s+f>1.00001f) continue;
                        float x=clamp(U+s*span,0.f,W-1.001f), y=clamp(V0+f*span,0.f,H-1.001f);
                        int idx=at(int(x),int(y));
                        float fx=x-int(x), fy=y-int(y);
                        auto fetch=[&](auto get) {
                            auto lt=get(idx)*(1-fx)+get(idx+1)*fx;
                            auto lb=get(idx+W)*(1-fx)+get(idx+W+1)*fx;
                            return lt*(1-fy)+lb*fy;
                        };
                        float coverage=fetch([&](int n){return alpha[n];})*opacity;
                        if(coverage<.001f) continue;
                        V col=fetch([&](int n){return rgb(tex[n]);})*light;
                        Pixel &dst=pixels[j*width+k];
                        dst=pack(mix(rgb(dst),col,coverage));
                    }
                };
                triangle(prev[i-1],prev[i],row[i-1],x0,y0,step);
                triangle(row[i],row[i-1],prev[i],u,v,-step);
            }
            swap(row,prev);
        }
    }
};


// A round head with a shallower backing for the yarn and added nose relief.
// Its attachment is the neck, so a tilt changes the silhouette at the chin.
struct Skull {
    V center, nose;
    float radius;
    Joint hinge;
    V shift;
    V point(float x,float y) const {
        V p{x,y};
        float v=min(2.1f,(p-center).r2(radius,radius));
        p.z=radius*(.81f-.52f*v+.084f*v*v+.12f*expf(-(p-nose).r2(.17f*radius,.17f*radius)));
        return p;
    }
    V operator()(float x,float y) const {
        V p=point(x,y);
        return project(p,hinge(p)+shift);
    }
};

// Matte wooden lids sweep over painted eyes. Work in the mesh's local space,
// sampling the varnish above and below the eye to preserve the warm side light.
void lid(Image &im,V center,float rx,float ry,float slope,float close,float gaze=0,float down=0) {
    if(close<=0 && gaze==0 && down==0) return;
    int x0=center.x-2*rx-2, y0=center.y-2*ry-2;
    int width=int(4*rx)+6, height=int(4*ry)+6;
    vector<Pixel> local(width*height);
    for(int j=0;j<height;j++)
        std::copy_n(im.begin()+at(x0,y0+j),width,local.begin()+j*width);
    auto get=[&](int x,int y) {
        return rgb(local[clamp(y-y0,0,height-1)*width+clamp(x-x0,0,width-1)]);
    };
    for(int y=y0;y<y0+height;y++) for(int x=x0;x<x0+width;x++) {
        float u=(x-center.x)/rx, v=(y-center.y-(x-center.x)*slope)/ry;
        float w=ease(2.6,1.75,sq(u)+sq(v));
        if(!w) continue;
        V skin=mix(get(x,center.y-ry*1.48f+(x-center.x)*slope),
                   get(x,center.y+ry*1.39f+(x-center.x)*slope),clamp(.5f+.34f*v,0.f,1.f));
        float arc=.36f-.38f*sq(u);
        float edge=-1.42f+(arc+1.42f)*close;
        float cover=max(ease(edge+.13f,edge-.13f,v),ease(.78f,.98f,close));
        float lash=ease(.23f,.085f,abs(v-edge))*ease(1.23f,.94f,abs(u))*ease(.14f,.7f,close);
        V eye=get(x-int(roundf(gaze)),y-int(roundf(down)));
        V c=mix(mix(eye,skin,cover),{49,21,13},lash);
        im[at(x,y)]=pack(mix(get(x,y),c,w));
    }
}
// A little crescent opens on the vowel of a line. Both corners stay put.
void voice(Image &im, V center, float radius,float slope,float opening) {
    if(opening<=0) return;
    for(int y=center.y-radius;y<center.y+radius;y++) for(int x=center.x-radius;x<=center.x+radius;x++) {
        float u=(x-center.x)/radius;
        float v=(y-center.y-(x-center.x)*slope)/radius;
        float arc=max(0.f,1-u*u);
        float upper=-.35f*u*u-.19f*arc*opening, lower=upper+.6f*opening*arc;
        float shape=ease(upper-.065f,upper,v)*ease(lower+.065f,lower,v)*ease(1,.8f,abs(u));
        V tone=mix({65,23,12},{149,66,37},ease(.18f,.3f,v)*arc);
        auto &c=im[at(x,y)];
        c=pack(mix(rgb(c),tone,shape*ease(0,.2f,opening)));
    }
}
struct Set {
    Image reference=readImage(), background=readImage();
    std::map<string,Matte> shapes;
    void part(const string &name,const string &contour) { shapes[name].path(contour); }
    void hole(const string &name,const string &contour) { shapes.at(name).path(contour,true); }
    const Matte &operator[](const string &name) const { return shapes.at(name); }
    // Keep the original camera outside the clean-up area (e.g. contact shadows).
    void patch(int l,int t,int r,int b,int feather=24) {
        for(int y=0;y<H;y++) for(int x=0;x<W;x++) {
            auto &c=background[at(x,y)];
            c=pack(mix(rgb(reference[at(x,y)]),rgb(c),ease(0,feather,min({x-l,r-x,y-t,b-y}))));
        }
    }
};
} // namespace studio

