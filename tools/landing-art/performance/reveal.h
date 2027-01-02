#pragma once
#include "studio.h"

namespace studio {
// The shop is an orthographic miniature. Solve the legs in the side plane,
// then add the depth of each foot along the diagonal of the carpet.
struct Reveal : Set {
    Reveal() {
        part("head",R"(M 861 294 C 866 269 893 259 916 270 Q 936 274 931 308
            Q 927 329 910 331 L 892 336 Q 858 348 851 319 Q 847 304 861 294 Z)");
        part("body",R"(M 881 339 L 896 329 899 321 909 325 910 335 Q 922 339 934 365
            L 939 384 919 397 914 413 881 417 884 389 876 369 Z)");
        part("arm",R"(M 877 350 Q 887 342 893 361 L 869 405 863 403 854 427
            Q 858 452 849 442 L 844 449 Q 835 449 837 438 L 846 422 856 401
            851 397 Q 853 387 859 384 Z)");
        // Only the shin of the far leg is visible in the key pose. The
        // hidden upper thigh uses the near leg's continuous wool surface.
        part("farShoe",R"(M 844 512 L 834 526 Q 835 532 846 533 L 851 539
            Q 874 546 870 534 L 856 525 856 518 Z)");
        part("near",R"(M 884 398 Q 863 423 882 471 L 902 537 Q 922 539 941 527
            L 928 490 912 408 908 396 Z)");
        part("nearShoe",R"(M 920 532 L 919 550 927 554 935 549 Q 943 550 957 542
            Q 959 534 939 535 L 932 526 Z)");
        part("coat",R"(M 914 421 Q 915 400 925 396 L 957 376 962 374 990 388
            Q 996 393 1000 408 L 1018 485 1002 488 1004 492 Q 981 506 977 496
            Q 957 510 930 503 L 929 495 912 494 Z)");
        part("grasp",R"(M 923 370 L 935 366 939 370 951 354
            Q 962 343 966 356 L 963 365 961 375 958 375 958 363
            L 948 367 936 381 925 384 Z)");
    }
    struct Bone {
        V origin, joint, x, y;
        Bone(V a,V b,V c,V d):origin(a),joint(c) {
            V u=b-a, v=d-c;
            float s=1/u.r2(1,1);
            float m=s*(u.x*v.x+u.y*v.y), n=s*(u.x*v.y-u.y*v.x);
            float r=1/sqrtf(m*m+n*n);
            x={m,n};
            y={-n*r,m*r};
        }
        V operator()(V p) const {
            V q=p-origin;
            return joint+x*q.x+y*q.y;
        }
    };
    Image render(float t) const {
        Frame frame{background};
        Image actor=reference;
        float step=min(1.f,t*1.53f-4.f);
        float finish=ease(0,1,step);
        float stride=step<0 ? 73*step : 30*finish;
        float phase=step*pi;
        float arc=sq(sinf(phase)), swing=cosf(phase)*(1-finish);
        V hip={885+stride,401+stride*.135f-5*arc};
        float size=1+stride*.00047f;
        auto world=[&](V p) { return hip+(p-V{897,401})*size; };
        auto leg=[&](bool near) {
            float start=2*floorf((step+(near?0:1))*.5f)-(near?0:1);
            if(!near) start=min(-1.f,start);
            float u=step-start;
            float lift=ease(1,2,u);
            float contact=73*start+36;
            float reach=(!near&&start>=-1)?52:146;
            float x=contact+reach*lift;
            // Plant on a specific floor coordinate for the entire stance.
            float ground=534+x*.135f+(near?6:-1);
            float air=16*sq(sinf(pi*max(0.f,u-1)));
            V ankle={885+x,ground-16*size-air};
            V root=hip+V{near?-2.f:2.f,0};
            V delta=ankle-root;
            float dist=sqrtf(delta.r2(1,1));
            float bend=sqrtf(max(0.f,sq(70*size)-sq(dist*.5f)));
            V knee=mix(root,ankle,.5f)+V{delta.y,-delta.x}*(bend*(.56f-.48f*finish)/dist);
            V sole=near?V{927,535}:V{849,521};
            float toe=near?-.27f:.36f;
            float roll=.33f*beat(u,.79f,1.18f,1.27f,1.81f)-.18f*beat(u,1.62f,1.91f,1.91f,2);
            Joint pitch(sole,0,0,roll-toe);
            frame.shadow({ankle.x+6,ground},37,9,.42f-.015f*air);
            frame.draw(reference,(*this)[near?"nearShoe":"farShoe"],[&](float px,float py){
                return ankle+(pitch(V{px,py})-sole)*size;
            },near?1:.91f,1);
            Bone thigh({896,403},{902,470},root,knee);
            Bone shin({902,470},{927,535},knee,ankle);
            frame.draw(reference,(*this)["near"],[&](float px,float py){
                V p{px,py};
                return mix(thigh(p),shin(p),ease(445,483,py));
            },near?1.04f:.86f,1);
        };
        frame.shadow({hip.x+4,534+stride*.135f},112*size,25*size,.26f);
        leg(false);
        leg(true);
        float swingArm=(1-swing)*.302f;
        float tilt=.036f*sinf(phase)-.065f*finish;
        Joint shoulder({885,357,1},.11f*swing,0,-swingArm);
        Joint upper({897,400,4},0,.081f*swing,tilt);
        Joint jaw({901,330,13},.088f*arc,.08f*finish,-.039f*sinf(phase));
        auto body=[&](V p){ return world(upper(p)); };
        frame.draw(actor,(*this)["body"],[&](float x,float y){ return body({x,y}); },1,1);
        float closed=blink(t,.82f)+blink(t,2.53f);
        lid(actor,{912,305},3,4,-.26f,closed);
        lid(actor,{927,301},2,3,-.31f,closed);
        frame.draw(actor,(*this)["head"],[&](float x,float y){ return body(jaw({x,y,26})); },1,1);
        V handle={956,357};
        V grip=body(handle)+V{3*swing,3*sinf(phase)};
        Joint hook(handle,.026f*arc,.10f*swing,-.062f*sinf(phase-.85f));
        frame.draw(actor,(*this)["coat"],[&](float x,float y){
            return grip+(hook({x,y})-handle)*size;
        },1,1);
        frame.draw(actor,(*this)["grasp"],[&](float x,float y){
            return mix(body({x,y}),grip+(V{x,y}-handle)*size,ease(930,951,x));
        },1,1);
        frame.draw(actor,(*this)["arm"],[&](float x,float y){
            return body(shoulder({x,y}));
        },1,1);
        return std::move(frame.pixels);
    }
};
} // namespace studio
