#pragma once
#include "studio.h"

namespace studio {
struct Scan : Set {
    bool tall;
    explicit Scan(bool vertical):tall(vertical) {
        shapes["head"].path(R"(M 307 197 C 269 127 315 62 409 50
           Q 453 22 521 71 Q 601 83 631 164 L 671 276
           C 710 376 651 408 573 416 Q 548 428 505 417
           Q 475 420 421 361 Q 347 356 316 318 Q 282 267 307 197 Z)",false,700);
        shapes["body"].path(R"(M 158 963 Q 169 761 223 698
          Q 201 699 171 657 Q 134 635 156 592 L 202 548 221 549
          Q 218 530 263 505 Q 275 500 311 444 Q 334 413 369 415
          L 393 401 399 344 463 335 470 407 Q 482 412 482 443
          Q 515 472 500 550 Q 488 625 506 678 Q 544 725 491 760
          L 501 856 Q 551 901 548 954 L 492 952 478 911 Q 471 963 457 916
          L 451 853 431 778 Q 456 846 452 967 Z)",false,700);
        shapes["arm"].path(R"(M 153 595 L 125 501 Q 66 435 80 391 L 92 354
          Q 95 350 105 351 L 94 244 Q 92 214 120 215 L 169 212
          Q 189 212 190 237 L 212 425 Q 216 450 179 451 L 168 480
          Q 177 517 204 548 Q 232 547 248 586 Q 244 674 176 660
          Q 137 651 153 595 Z)",false,700);
    }
    Image render(float t) const {
        Frame frame{background,tall,tall?Camera{1.095f,-460,647}:Camera{}};
        Image actor=reference;
        float lift=1-1.075f*ease(.04f,.9f,t)+.075f*ease(.85f,1.21f,t);
        float adjust=beat(t,.83f,1.33f,1.77f,2.2f);
        float tap=beat(t,1.51f,1.64f,1.72f,1.94f);
        float result=ease(1.86f,2.34f,t);
        float lean=beat(t,.85f,1.49f,1.6f,2.37f);
        V shift={-10*lean+6*lift,2*sinf(4*t)+7*result,9*lean};
        float eye=blink(t,.39f)+blink(t,1.86f);
        lid(actor,{1064,257},9,13,.18f,eye,1.4f*result,2*result);
        lid(actor,{1005,216},4,13,.13f,eye,0,2*result);
        Skull head{{1188,222},{1013,257},198,
            Joint({1130,348,42},-.127f*lift-.132f*result+.068f*lean,.092f*lean,
                -.125f*lift-.115f*result+.062f*lean),shift};
        auto body=[&](float x,float y) {
            V p{x,y};
            float sleeve=ease(1118,1195,x)*ease(573,843,y);
            return p+shift*ease(835,447,y)+V{11*lift+4*sinf(t*4),0}*sleeve;
        };
        frame.draw(actor,(*this)["body"],body);
        frame.draw(actor,(*this)["head"],[&](float x,float y) {
            return head(x,y);
        },1-.023f*result,3);
        // Bury the two duplicate thumbnails until after the shutter closes.
        for(int y=236;y<436;y++) for(int x=810;x<909;x++) {
            float v=(y-239+(x-814)*.07f)/199;
            float u=(x-814-20*v)/69;
            if(u<.04f || u>.96f || v<.014f || v>.969f) continue;
            Pixel &pixel=actor[at(x,y)];
            V c=rgb(pixel);
            float shutter=beat(t,1.607f,1.66f,1.72f,1.84f);
            if(v>.607f) {
                float r=sqrtf(V{(u-.5f)*69,(v-.793f)*199}.r2(1,1));
                V key=mix({51,35,27},{255,239,219},ease(14-3*tap,12-3*tap,r));
                c=mix(key,c,ease(1.71f,1.9f,t));
            }
            float sweep=ease(.63f,1.47f,t)*.605f;
            c=mix(c,{255,239,188},.52f*ease(.066f,0,abs(v-sweep))*adjust);
            pixel=pack(c*(1-.74f*shutter));
        }
        Joint elbow({913,600,41},.263f*lift,.11f*lift,-.38f*lift+.06f*adjust-.057f*result);
        Joint wrist({852,481,53},.17f*lift,.11f*lift,.17f*lift-.043f*adjust-.015f*tap);
        frame.draw(actor,(*this)["arm"],[&](float x,float y) {
            V p{x,y,49};
            V q=elbow(mix(p,wrist(p),ease(560,478,y)));
            q=q+shift+V{9*lift+12*result,29*lift-7*tap+8*result,0};
            return mix(body(x,y),project(p,q),ease(630,509,y));
        },1-.05f*lift,3);
        return std::move(frame.pixels);
    }
};
} // namespace studio
