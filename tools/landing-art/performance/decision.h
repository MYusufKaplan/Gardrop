#pragma once
#include "studio.h"
namespace studio {
struct Decision : Set {
    bool tall;
    Image torso=reference;
    explicit Decision(bool portrait):tall(portrait) {
        part("head", R"(M 894 261 Q 840 225 844 165 Q 854 70 945 27
           L 980 14 Q 1005 0 1028 17 L 1049 24 Q 1140 24 1201 132 L 1235 181
           Q 1276 264 1201 309 Q 1158 330 1081 340 L 1010 344
           Q 964 362 919 342 Q 887 327 894 280 Z)");
        // The chin must turn with the eyes and ears, in front of the neck.
        part("chin", R"(M 985 269 L 1092 256 1084 292
           Q 1045 330 997 330 L 985 325 Z)");
        shapes["body"].path(R"(M 267 960 Q 206 801 305 673
            Q 239 687 218 622 L 226 587 260 539 279 524 304 492
            Q 331 368 378 376 L 454 359 Q 464 342 461 287
            L 524 285 Q 523 339 536 365 L 598 391 760 451 Q 832 463 810 551
            L 778 595 621 951 Z)",false,550);
        shapes["hand"].path(R"(M 224 584 L 181 514 Q 157 453 178 409 L 160 326
          Q 154 294 182 290 L 233 283 Q 252 280 258 297 L 305 461
          Q 311 486 290 493 L 240 507 Q 248 526 263 541
          C 319 609 264 672 224 584 Z)",false,550);
        shapes["camel"].path(R"(M 378 950 L 429 508 Q 435 470 461 461 L 514 436
          Q 566 409 600 386 L 623 381 Q 636 338 704 390 L 757 452
          Q 776 469 774 505 L 822 788 757 951 Z)",false,550);
        shapes["camel"].path(R"(M 583 325 Q 608 284 640 315
          Q 662 348 623 364 L 618 396 608 395 613 364
          Q 644 351 634 324 Q 612 300 589 330 Q 581 332 583 325 Z)",false,550);
        shapes["foreground"].path("M 1288 956 Q 1320 837 1375 738 Q 1507 561 1534 402 L 1676 72 1676 960 Z");
        // Extend the shaded neck up behind the chin for the upward glance.
        for(int y=284;y<334;y++) for(int x=1009;x<1078;x++) {
            V skin=rgb(reference[at(clamp(x,1014,1073),334+(334-y)/3)]);
            float depth=ease(334,288,y);
            torso[at(x,y)]=pack(skin*(1-.26f*depth));
        }
        // The moving wrist reveals the inside of the curled cotton cuff.
        for(int y=528;y<634;y++) for(int x=762;x<=841;x++) {
            auto &c=torso[at(x,y)];
            if(c.g < c.r*.76f) c=reference[at(847+(x%25),548+(y%69))];
        }
    }
    Image render(float t) const {
        Frame frame{background,tall,tall?Camera{1.10f,-642,642}:Camera{}};
        Image actor=reference;
        float glance=beat(t,.08f,.36f,.46f,.91f);
        float up=1.11f*ease(.33f,1.06f,t)-.11f*ease(1.02f,1.33f,t);
        float walk=ease(1.21f,2.15f,t);
        float lift=beat(t,.12f,.79f,.98f,1.54f);
        float lower=ease(.74f,1.71f,t);
        V shift={6*glance+11*up+65*walk,9*glance-3*up+6*(walk+sinf(5*walk)),16*walk};
        float shut=blink(t,.36f)+blink(t,1.57f);
        lid(actor,{917.5f,254},8.5f,12.5f,-.32f,shut);
        lid(actor,{1007,239},11,14,-.23f,shut);
        // Keep the far eyelid's skin sample clear of the hairline.
        for(int y=232;y<280;y++) for(int x=902;x<911;x++) {
            auto &c=actor[at(x,y)];
            c=pack(mix(rgb(reference[at(x,y)]),rgb(c),ease(909,911,x)));
        }
        Skull head{{1047,185},{955,264},214,
            Joint({1046,321,56},-.103f*glance+.095f*up,.17f*up,.064f*up-.077f*glance),
            shift+V{5*up,0}};
        auto body=[&](float x,float y){
            V v=V{x,y}+shift;
            v.y+=max(0.f,y-v.y)*ease(793,938,y);
            return v;
        };
        // Continue the yarn behind the brass hook and the neck. The hanger
        // itself only belongs to the jacket, so it travels with Su's hand.
        for(int y=295;y<335;y++) for(int x=1126;x<1199;x++) {
            auto &c=actor[at(x,y)];
            float w=beat(x,1126,1132,1195,1199)*ease(295,301,y);
            c=pack(mix(rgb(c),rgb(reference[at(x+15,y-31)]),w));
        }
        for(int y=296;y<347;y++) for(int x=1008;x<1083;x++)
            actor[at(x,y)]=reference[at(1110+(x-1008)%20,294+(y-296)%28)];
        frame.draw(actor,(*this)["head"],head,1+.025f*up,3);
        frame.draw(torso,(*this)["body"],body);
        frame.draw(reference,(*this)["chin"],head,1+.025f*up,3);
        Joint arm({823,604,39},.21f*lower,-.12f*walk,-.43f*lower+.064f*glance);
        Joint hand({768,523,33},.095f*lower,.375f*lower,-.16f*lower);
        frame.draw(reference,(*this)["hand"],[&](float x,float y){
            V p{x,y,37};
            V q=arm(mix(p,hand(p),ease(585,491,y)));
            q=project(p,q+shift+V{-4*lower,12*lower,-22*lower});
            return mix(body(x,y),q,ease(638,577,y));
        },1-.034f*lower,3);
        float sway=.056f*sinf(t*5.4f)-.07f*walk;
        Joint jacket({1171,422,56},.06f*lift,.2f*walk,sway);
        frame.draw(reference,(*this)["camel"],[&](float x,float y) {
            V p{x,y,54-26*sq((x-1160)/215)};
            V q=project(p,jacket(p)+shift+V{14*lift,-29*lift,24*lift+27*walk});
            q.y+=max(0.f,y-q.y)*ease(742,935,y);
            return q;
        },1+.024f*lift);
        if (!tall) frame.draw(actor,(*this)["foreground"],[](float x,float y){ return V{x,y}; });
        return std::move(frame.pixels);
    }
};
} // namespace studio
