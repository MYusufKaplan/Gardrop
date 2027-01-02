#pragma once
#include "studio.h"
namespace studio {
// The chair. Different miniature sets for tall and wide screens, same acting.
struct Chair : Set {
    bool tall;
    explicit Chair(bool portrait):tall(portrait) {
        if(!tall) {
            patch(419,-60,782,680,38);
            part("head", R"(M 501 114 Q 480 99 485 84 C 472 55 515 16 553 26 Q 587 32 580 63
                Q 607 55 625 67 C 648 65 667 84 673 123 Q 676 135 686 137 Q 706 140 698 157
                Q 690 171 707 172 L 706 175 Q 685 174 695 157 Q 701 145 685 143 L 671 137
                Q 683 165 662 187 Q 642 216 600 210 Q 541 232 509 179 L 506 184 502 181
                Q 510 172 499 156 Q 496 169 501 174 L 498 177 Q 481 165 493 141
                Q 484 132 501 114 Z)");
            part("body", R"(M 610 191 L 638 194 638 220 Q 655 221 656 237 L 679 250
                691 262 716 279 Q 735 280 735 315 Q 736 361 688 348 Q 688 358 681 360
                L 685 379 Q 708 406 704 503 L 695 710 592 710 604 635 590 710 494 710
                Q 530 490 561 414 L 510 375 Q 490 388 472 357 Q 451 332 488 305
                L 561 252 Q 574 242 590 239 Q 593 219 610 219 Z)");
            hole("body", "M 532 361 L 538 354 534 341 565 322 Q 573 334 576 354 L 585 361 581 374 557 386 Z");
            part("arm", R"(M 679 245 Q 657 238 660 220 Q 662 208 676 208 L 663 195
                Q 659 186 667 189 Q 680 193 687 207 Q 696 213 702 246 L 718 285
                Q 724 302 706 304 Q 695 303 690 282 Z)");
        } else {
            patch(57,340,468,1140,32);
            part("head", R"(M 151 516 Q 118 505 122 467 C 119 421 174 395 208 407 Q 242 417 239 452
                Q 267 444 292 457 Q 336 461 348 526 Q 350 537 359 538 Q 385 540 375 561
                Q 367 574 385 576 L 383 578 Q 362 576 372 558 Q 377 547 361 546 L 347 543
                Q 364 580 337 603 Q 312 638 260 630 Q 190 658 156 588 L 154 599 146 600
                Q 155 588 140 568 L 143 587 131 587 Q 115 576 132 551 Q 119 539 151 516 Z)");
            part("body", R"(M 279 611 L 309 611 310 640 Q 330 642 332 661 L 375 684
                406 705 C 446 719 438 808 371 790 Q 370 804 365 805 L 368 826
                Q 399 861 389 1013 L 384 1160 276 1160 278 1131 273 1160 167 1160
                Q 190 943 220 870 L 150 823 Q 137 836 111 799 Q 89 768 161 724
                L 225 676 Q 237 665 255 662 Q 257 638 278 639 Z)");
            hole("body", "M 185 804 Q 203 800 192 782 L 227 762 242 800 249 806 244 821 216 837 Z");
            part("arm", R"(M 369 678 Q 353 671 341 659 Q 332 645 343 633 Q 348 624 357 626
                L 341 609 Q 339 599 348 604 Q 362 610 371 628 Q 383 637 388 667
                L 408 717 Q 413 740 391 739 Q 379 735 376 712 Z)");
        }
    }
    Image render(float t) const {
        Frame frame{background};
        Image actor=reference;
        float k=tall?1.19f:1;
        V base=tall?V{302,807}:V{631,360};
        V neck=tall?V{293,628,15}:V{623,208,13};
        V skull=tall?V{246,544}:V{584,139};
        V nose=tall?V{334,568}:V{649,155};
        V finger=tall?V{344,607}:V{664,192};
        V elbow=tall?V{398,740}:V{708,304};
        // Glance down the pile, hesitate, then light up on the thought.
        float study=beat(t,.18f,.83f,1.57f,2.02f);
        float tip=beat(t,.76f,1.14f,1.51f,1.88f);
        float idea=1.24f*ease(1.82f,2.17f,t)-.33f*ease(2.15f,2.42f,t);
        float turn=ease(2.45f,3.04f,t);
        float breath=2.1f*sinf(t*3.55f);
        float weight=9*study+4*tip-7*idea+8*turn;
        V shift=V{weight,3*study+1.8f*tip-5*idea+breath+4*turn,10*study}*k;
        auto spine=[&](float x,float y){
            float hip=ease(base.y+264*k,base.y,y), up=ease(base.y+16*k,neck.y,y);
            float shoulder=ease(base.x-32*k,base.x-117*k,x)*up;
            return V{x,y}+V{weight*.55f*hip,0,0}*k+
                V{weight*.45f,shift.y/k-5*idea*shoulder,shift.z}*(k*up);
        };
        frame.draw(actor,(*this)["body"],spine);
        float close=blink(t,.49f)+blink(t,1.73f)+blink(t,2.73f);
        float gaze=study-1.5f*turn;
        lid(actor,tall?V{291,562}:V{621,152},8.5f*k,8*k,-.35f,close,gaze,2*study);
        lid(actor,tall?V{335,538}:V{660,134},5*k,8*k,-.32f,close,gaze,2*study);
        float pitch=-.135f*study+.085f*idea-.19f*turn;
        float yaw=.125f*study-.07f*tip-.19f*turn;
        float roll=.082f*study+.108f*tip-.131f*idea+.184f*turn;
        Skull head{skull,nose,92*k,Joint(neck,pitch,yaw,roll),shift};
        frame.draw(actor,(*this)["head"],[&](float x,float y){
            V v=head(x,y);
            float bun=ease(skull.y-44*k,skull.y-105*k,y);
            v.x+=bun*k*(3*beat(t,1.82f,2.08f,2.12f,2.36f)-2*study);
            return v;
        },1-.026f*study+.025f*idea,2);
        // Keep physical contact at the fingertip until the last beat.
        V target=head(finger.x,finger.y)+V{11*idea+6*turn,16*idea+6*turn}*k;
        V low=spine(elbow.x,elbow.y);
        Joint hand(elbow,.1f*idea,0,.1f*idea+.05f*tip);
        V correction=target-hand(finger)-(low-elbow);
        frame.draw(actor,(*this)["arm"],[&](float x,float y){
            V p{x,y};
            return hand(p)+(low-elbow)+correction*ease(elbow.y,finger.y+19*k,y);
        },1,2);
        return std::move(frame.pixels);
    }
};
} // namespace studio
