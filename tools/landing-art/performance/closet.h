#pragma once
#include "studio.h"
namespace studio {
// Four miniature pieces have different weights. Their arrival times also
// drive the reaction in Ela's wrist, her head and the light on her hand.
struct Closet : Set {
    bool tall;
    struct Piece { const char *name; V center; V high; float impact, gravity, roll; };
    const Piece pieces[4]={
        {"shirt",{893,495},{817,292},1.30f,1,.55f},
        {"navy",{1064,380},{836,82},1.91f,1.15f,-.57f},
        {"shoes",{1225,281},{816,-109},2.50f,1.29f,.75f},
        {"trench",{1419,217},{773,-353},3.32f,.77f,-.5f}
    };
    explicit Closet(bool portrait):tall(portrait) {
        part("ela",R"(M 368 952 Q 382 847 437 800 L 445 762 Q 393 759 411 711
            L 418 692 Q 336 498 431 463 L 472 426 479 430 478 383 534 381 535 434
            Q 563 440 566 467 L 601 488 662 554 Q 695 558 697 621
            L 681 677 Q 677 730 640 761 Q 655 774 651 809 Q 681 843 692 952 Z)");
        part("head",R"(M 276 196 C 205 179 203 55 304 27 Q 356 3 390 22 Q 456 26 438 103
            Q 534 80 599 154 Q 618 182 622 230 C 630 281 681 234 687 294
            Q 671 330 696 330 L 698 344 692 346 691 340 Q 652 335 672 297
            Q 684 274 639 273 L 617 257 Q 658 384 553 415 Q 515 428 455 407
            C 406 436 315 412 279 336 L 269 336 Q 258 357 248 355 L 267 327
            Q 207 324 244 315 Q 209 231 276 196 Z)");
        part("chin",R"(M 607 530 L 599 480 Q 574 476 575 451 Q 580 421 610 425
            L 581 404 Q 573 388 594 393 Q 639 406 649 448 L 648 513 668 572
            Q 661 599 627 582 Z)");
        part("phone",R"(M 518 719 Q 517 630 580 644 L 604 664 696 626 Q 721 601 752 600
            Q 751 589 768 588 L 890 579 Q 941 576 932 606 L 923 614 913 620
            Q 812 669 750 661 C 710 659 675 703 585 730 L 561 756 Z)");
        part("shirt",R"(M 820 524 L 831 509 Q 842 468 885 435 L 898 431 914 418
            Q 934 417 950 428 L 953 443 Q 966 453 967 483 Q 967 523 948 551
            Q 934 554 923 541 L 913 565 Q 869 576 846 553 L 852 532 Q 835 551 820 524 Z)");
        part("navy",R"(M 977 421 Q 990 374 1063 321 L 1078 296 1144 315 1142 340
            1149 346 Q 1137 420 1078 473 L 1026 453 978 432 Z)");
        part("shoes",R"(M 1161 289 Q 1180 239 1207 242 L 1244 220 Q 1257 217 1261 254
            L 1241 270 1233 267 Q 1189 315 1163 302 Z)");
        part("shoes",R"(M 1208 330 Q 1214 301 1236 277 L 1278 251 Q 1294 246 1296 284
            L 1282 303 1275 300 Q 1239 357 1208 336 Z)");
        part("trench",R"(M 1308 201 L 1326 177 1331 181 1370 127 1358 128 1359 122
            Q 1397 70 1459 120 L 1456 123 1439 116 1511 189 1515 185 1530 202
            1526 208 1531 211 1509 229 1499 217 1491 218 1456 174 1459 203
            Q 1509 220 1517 279 L 1506 285 Q 1496 239 1463 217 Q 1475 263 1465 345
            Q 1438 348 1413 337 L 1416 331 1378 319 1371 343 Q 1304 328 1313 302
            Q 1328 259 1378 198 L 1381 173 1347 211 1327 222 1310 209 Z)");
    }
    Image render(float t) const {
        Camera lens=tall?Camera{1.115f,-182,626}:Camera{};
        Frame frame{background,tall,lens};
        Image actor=reference;
        float load=0, pulse=0, bob=0;
        for(auto &piece:pieces) {
            float s=t-piece.impact;
            load+=piece.gravity*(beat(s,-.08f,.043f,.049f,.24f)-.31f*beat(s,.10f,.25f,.25f,.38f));
            pulse+=beat(s,-.19f,-.015f,.05f,.26f);
            bob+=beat(s,-.058f,.084f,.09f,.28f);
        }
        float catchUp=1-ease(.01f,.73f,t), surprise=beat(t,.32f,.86f,1.05f,1.47f);
        float look=ease(2.85f,3.72f,t), rise=ease(3.46f,4,t);
        V chest={-8*catchUp+7*look+3*sinf(3*t),-5*surprise+3*look+1.65f*sinf(t*4),0};
        auto trunk=[&](float x,float y){
            return V{x,y}+chest*ease(814,450,y);
        };
        auto grip=[&](float x,float y){
            V p{x,y,18+(x-551)*.17f};
            Joint arm({528,705,18},-.13f*rise,.16f*catchUp,.158f*catchUp+.034f*load-.014f*surprise-.144f*rise);
            return mix(trunk(x,y),project(p,arm(p))+chest,ease(567,714,x));
        };
        V target=grip(842,590);
        frame.draw(reference,(*this)["ela"],[&](float x,float y){
            return mix(trunk(x,y),grip(x,y),ease(559,679,x)*beat(y,582,637,693,751));
        });
        float closed=blink(t,.5f)+blink(t,2.34f)+blink(t,3.54f);
        lid(actor,{523,309},17,16,-.36f,closed,1-2*look,3*look+2*bob);
        lid(actor,{600,268},9,15,-.34f,closed,1-2*look,3*look+2*bob);
        float nod=.057f*catchUp-.085f*surprise+.143f*look+.041f*bob;
        Skull head{{433,264},{581,314},181,Joint({503,404,41},-nod,.082f*surprise-.08f*look,nod*.76f),chest};
        frame.draw(actor,(*this)["head"],[&](float x,float y){return head(x,y);},1+.02f*surprise-.03f*look,3);
        V touch=head(586,398)-V{586,398}+V{4,8}*surprise;
        frame.draw(actor,(*this)["chin"],[&](float x,float y){
            return mix(trunk(x,y),V{x,y}+touch,ease(562,433,y));
        });
        frame.draw(actor,(*this)["phone"],grip,1+.075f*pulse,2);
        for(auto &piece:pieces) {
            float s=t-piece.impact;
            if(s>.025f) continue;
            V start=tall?piece.high:piece.center;
            float entry=1-ease(piece.impact-3.2f,piece.impact-1.22f,t);
            float u=clamp(1+s/(.94f/piece.gravity),0.f,1.f);
            float drop=u*u;
            float arc=4*u*(1-u);
            start.x+=tall?14*sinf(4*t+piece.impact):180*entry;
            start.y-=tall?257*entry:81*entry;
            V center=mix(start,target,drop);
            center.y+=10*sinf(t*4+piece.impact*6)*(1-u)-arc*66;
            center.x+=arc*(tall?-27:13);
            float yaw=.3f*sinf(t*3+piece.impact*3)+.48f*drop;
            float size=(tall?1.05f:1.f)*(1+.075f*arc-.966f*ease(.58f,1,u));
            float spin=.085f*sinf(t*4+piece.impact)+piece.roll*(entry-.98f*drop);
            Joint angle({},.24f*arc+.42f*drop,yaw,spin);
            frame.draw(reference,(*this)[piece.name],[&](float x,float y){
                V q=V{x,y}-piece.center;
                q.z=22-.0021f*sq(q.x)+6*arc*sinf(.046f*q.y-t*6);
                // Hems lag the shoulders as the hanger swings around.
                q.x+=6*arc*sinf(.018f*q.y-t*8);
                V p=angle(q);
                return center+p*(size*640/(640-p.z));
            },1-.08f*yaw,2,1-ease(.95f,1,u));
        }
        return std::move(frame.pixels);
    }
};
} // namespace studio
