#pragma once
#include "studio.h"

namespace studio {
// A single synchronous negative for the split. The player stacks its two
// halves in portrait. Both performers share a clock even during a seek.
struct Call : Set {
    Call() {
        part("ela",R"(M 233 950 Q 246 780 296 737 L 298 692 Q 262 705 225 661
          Q 201 642 218 592 Q 216 457 294 455 L 282 381
          C 212 417 172 345 152 286 Q 173 335 129 305 L 142 302
          Q 112 211 171 194 C 39 88 183 -18 268 26 Q 313 40 294 90
          C 400 77 461 122 482 221 Q 485 234 497 232 C 541 223 543 268 534 280
          Q 527 298 544 297 Q 569 298 558 326 L 553 327
          Q 563 301 541 304 Q 517 303 529 271 Q 539 236 486 247
          Q 510 354 420 384 L 423 400 Q 451 394 466 445
          Q 538 452 557 571 L 580 562 592 563 628 506 Q 642 479 697 459
          C 716 451 720 472 678 483 Q 709 494 740 479 Q 756 474 753 489
          Q 769 486 763 500 Q 729 534 655 536 L 631 590
          Q 650 617 621 657 Q 565 728 514 689 L 510 685 513 719 Q 577 787 557 951 Z)");
        part("su",R"(M 1218 949 L 1177 452 Q 1205 426 1254 429 L 1282 411 1288 394
          C 1209 368 1194 305 1197 249 Q 1182 122 1278 87
          Q 1415 13 1466 106 Q 1550 115 1557 233
          C 1596 383 1543 467 1412 440 L 1408 456
          Q 1463 461 1470 540 C 1526 634 1460 701 1394 700
          L 1397 734 Q 1459 819 1459 951 Z)");
        part("jacket",R"(M 845 951 L 951 528 Q 967 471 1041 459 Q 1081 347 1127 375
          Q 1158 394 1136 406 L 1131 415 Q 1175 402 1192 443
          Q 1212 447 1226 486 Q 1284 524 1285 558 L 1302 950 Z)");
        part("jacket",R"(M 1150 417 L 1153 393 Q 1153 388 1166 379
          C 1192 358 1155 324 1136 364 L 1128 361 C 1155 303 1211 369 1164 389
          L 1160 418 Z)");
    }
    Image render(float t) const {
        Frame frame{background};
        Image actor=reference;
        auto syllable=[&](float start,float length) {
            return beat(t,start,start+length*.38f,start+length*.6f,start+length);
        };
        float su=syllable(.24f,.21f)+.6f*syllable(.46f,.21f)+.93f*syllable(.69f,.27f)+.51f*syllable(1.03f,.32f);
        float ela=.9f*syllable(1.93f,.25f)+.49f*syllable(2.29f,.17f)+syllable(2.5f,.21f)+.87f*syllable(2.78f,.26f);
        float raise=beat(t,.13f,.8f,1.38f,1.89f);
        float show=beat(t,.71f,1.32f,1.58f,2.28f);
        float nod=beat(t,1.29f,1.58f,1.7f,1.96f);
        float answer=beat(t,1.79f,2.41f,2.91f,3.47f);
        float acknowledge=beat(t,2.77f,3.04f,3.08f,3.46f);
        V eBody={6*nod-7*answer,-6*answer+2*sinf(t*4),0};
        V sBody={4*raise-4*show,3*sinf(t*3)-6*raise,0};
        Skull eHead{{315,248},{448,294},190,
            Joint({373,374,53},-.136f*nod+.105f*answer,.098f*answer-.041f*nod,
                .118f*nod-.069f*answer-.036f*raise+.014f*ela),eBody};
        Skull sHead{{1390,255},{1269,280},203,
            Joint({1334,370,45},.057f*show-.165f*acknowledge,-.102f*raise+.081f*answer,
                -.117f*show+.06f*answer-.117f*acknowledge-.013f*su),sBody};
        float eb=blink(t,.77f)+blink(t,1.7f)+blink(t,3.17f);
        float sb=blink(t,.07f)+blink(t,1.49f)+blink(t,2.86f);
        lid(actor,{384,280},19,13,-.3f,eb,2*answer,1.5f*nod);
        lid(actor,{462,240},8,13,-.34f,eb,1.5f*answer,1.5f*nod);
        lid(actor,{1243,234},8,12,.34f,sb,-2*raise,3*show);
        lid(actor,{1323,283},11,13,.35f,sb,-2*raise,3*show);
        voice(actor,{442,330},24,-.3f,ela);
        voice(actor,{1264,324},21,.15f,su);
        // Ela's open-hand gesture leads her response by a few frames.
        float shrug=.76f-.17f*raise+.13f*nod-.93f*beat(t,1.7f,2.28f,2.32f,2.67f)
            -.61f*beat(t,2.44f,2.74f,2.89f,3.41f);
        Joint elbow({562,624,0},.1f*shrug,.18f*shrug,.437f*shrug);
        Joint wrist({639,524,27},-.12f*shrug,0,-.25f*shrug);
        frame.clipR=835;
        frame.draw(actor,(*this)["ela"],[&](float x,float y){
            V p{x,y,38};
            V q=p+eBody*ease(775,450,y);
            float phone=ease(372,310,x)*ease(589,365,y);
            float headWeight=max(phone,ease(435,366,y));
            if (x<573 && y<594) q=mix(q,eHead(x,y),headWeight);
            if(x>516 && y>425) {
                V r=elbow(mix(p,wrist(p),ease(598,506,y)));
                q=mix(q,project(p,r)+eBody,ease(532,627,x)*ease(721,607,y));
            }
            return q;
        },1+.024f*answer,3);
        frame.clipL=836; frame.clipR=W-1;
        // Continue the knitted shoulder under the hanger along the grain
        // when Su drops her elbow. The blazer moves on a different pivot.
        for (int y=428; y<760; ++y) {
            int seam=y<487 ? 1197+(y-443)*.8f : y<550 ? 1233+(y-487)*.92f : 1292;
            for (int x=1175; x<seam+6; ++x) {
                auto &c=actor[at(x,y)];
                if (c.r<165 && y<692) c=reference[at(seam+10+(seam+6-x)%24,y)];
            }
        }
        frame.draw(actor,(*this)["su"],[&](float x,float y) {
            V p{x,y};
            V q=p+sBody*ease(763,437,y);
            float held=ease(1324,1386,x)*ease(618,435,y);
            return mix(q,sHead(x,y),max(held,ease(437,362,y)));
        },1-.018f*acknowledge,3);
        float swing=.045f*sinf(t*5.75f)-.038f*raise+.036f*show;
        Joint hanger({1103,418,42},.029f*raise,-.091f*show,swing);
        frame.draw(reference,(*this)["jacket"],[&](float x,float y) {
            V p{x,y,50-31*sq((x-1110)/224)};
            V q=project(p,hanger(p)+sBody+V{-12*raise+5*show,17-47*raise+7*show,19*raise});
            // Continue the jacket through the frame even at the top of the lift.
            q.y+=max(0.f,y-q.y)*ease(731,937,y);
            return q;
        },1+.024f*raise);
        return std::move(frame.pixels);
    }
};
} // namespace studio
