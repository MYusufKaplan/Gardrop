#pragma once
#include "studio.h"

namespace studio {
struct Snap : Set {
    bool tall;
    Image bed;
    explicit Snap(bool vertical):tall(vertical) {
        if(tall) bed=readImage();
        // Keep the same mattress, stripes and woodgrain during the lift.
        if (!tall) patch(165,119,913,1020,48);
        part("grip",R"(M 359 643 L 391 609 Q 407 588 416 543
            Q 449 428 538 392 L 574 207 Q 579 168 626 176 L 764 195
            Q 804 202 796 248 L 748 501 Q 784 522 794 611
            Q 801 672 765 804 Q 833 831 825 893 L 816 951 591 951
            Q 589 827 657 803 Q 641 757 646 707 Q 651 683 626 652
            L 531 637 Q 523 658 484 678 L 440 709
            Q 485 745 415 838 L 212 766 Q 259 616 359 643 Z)");
        part("thumb",R"(M 655 698 Q 647 679 623 647 C 602 609 623 578 658 599
            Q 675 610 715 655 L 745 681 736 753 679 737 Z)");
        part("shoulder",R"(M -2 -2 L 352 -2 Q 469 31 453 204 Q 508 286 449 326 Q 421 350 438 383
            Q 467 428 413 454 L 409 444 Q 439 425 411 394
            Q 383 352 420 320 Q 452 292 435 235 L 401 322
            Q 364 545 163 601 L 149 631 Q 213 649 230 762 Q 400 784 546 893 L 624 962 L -2 946 Z)");
    }
    // The camera feed sees the actual textile on the bed. Move inside the
    // calibrated quadrilateral until the press, then hold the captured image.
    void viewfinder(Image &tex,float t,float lower,float pan) const {
        float press=beat(t,2.01f,2.22f,2.37f,2.64f);
        float lock=beat(t,.99f,1.17f,2.2f,2.29f);
        float expose=beat(t,2.21f,2.265f,2.32f,2.44f);
        float focus=1-ease(.71f,1.32f,t);
        for(int y=201;y<610;y++) for(int x=520;x<785;x++) {
            V c{float(x),float(y)};
            float v=(y-209-.134f*(x-585))/323;
            float u=(x-585+57*v)/(194-3*v);
            int k=at(x,y);
            if (v>=0 && v<=1 && u>=0 && u<=1) {
                float cx=1133+(u-.5f)*(727+84*focus)+pan;
                float cy=464+(v-.5f)*(914+70*focus)+lower;
                int ix=clamp(int(cx),4,W-5), iy=int(abs(cy)); if(iy>H-5) iy=2*(H-5)-iy; iy=clamp(iy,4,H-5);
                const Image &source=tall?bed:background;
                V feed=rgb(source[at(ix,iy)]);
                V soft=(rgb(source[at(ix+3,iy+2)])+rgb(source[at(ix-3,iy-2)])+
                    rgb(source[at(ix+3,iy-2)])+rgb(source[at(ix-3,iy+2)]))*.25f;
                float dx=abs(u-.5f)*192,dy=abs(v-.5f)*320;
                float w=86-9*lock,h=136-22*lock;
                float edge=max(abs(dx-w)<1.3f&&dy<h&&dy>h-21,
                               abs(dy-h)<1.3f&&dx<w&&dx>w-21);
                V trim=mix({252,247,242},{255,200,86},lock);
                V screen=mix(mix(feed,soft,.43f+.5f*focus),trim,edge*(1-ease(2.21f,2.27f,t)));
                tex[k]=pack(screen*(1-.83f*expose));
            } else if (press>0) {
                float d=sqrtf((c-V{616,582}).r2(1,1));
                if (d<24) {
                    float a=max(ease(1.5f,.4f,abs(d-22)),ease(20-4*press,18-4*press,d));
                    tex[k]=pack(mix({34,23,12},{255,249,245},a));
                }
            }
        }
    }
    Image render(float t) const {
        Frame frame{background,tall,tall?Camera{1.30f,-470,463}:Camera{}};
        Image actor=reference;
        float lift=1-1.075f*ease(0,.94f,t)+.075f*ease(.92f,1.27f,t);
        float focus=beat(t,.89f,1.43f,1.65f,2.07f);
        float snap=beat(t,2.02f,2.23f,2.32f,2.65f);
        float inspect=ease(2.55f,3.55f,t);
        float x=-41*lift+19*focus+5*sinf(t*3.4f)+42*inspect;
        float y=134*lift+4*focus+3*sinf(t*4.3f)-7*snap-12*inspect;
        V offset={x,y,-84*lift+88*inspect};
        Joint wrist({613,586,28},.28f*lift-.11f*inspect,.14f*lift+.1f*inspect,.15f*lift-.121f*inspect-.032f*focus);
        auto grip=[&](V p){
            V q=project(p,wrist(p)+offset);
            float sleeve=ease(675,929,p.y); q.x-=(x+.5f*(q.x-p.x))*sleeve*.62f;
            q.y+=max(0.f,p.y-q.y)*ease(800,939,p.y);
            if(p.x<500) q.y+=85*ease(665,827,p.y)*inspect;
            return q;
        };
        viewfinder(actor,t,t<2.22f?y*.42f:0,t<2.22f?x*.86f:0);
        // Pivot the tip through a short arc. The pad compresses on contact.
        Joint thumb({692,706,42},.19f*snap,-.13f*snap,-.08f*snap);
        frame.draw(actor,(*this)["grip"],[&](float u,float v) {
            V p{u,v,28};
            return grip(p);
        },1-.042f*lift,3);
        frame.draw(actor,(*this)["thumb"],[&](float u,float v){
            V p{u,v,36};
            float w=ease(735,625,v);
            return grip(mix(p,thumb(p)+V{-13,-32,0}*snap,w));
        },1-.028f*lift,2);
        frame.draw(reference,(*this)["shoulder"],[&](float u,float v){
            float a=ease(0,290,u)*ease(946,350,v);
            return V{u,v}+V{8*focus+12*inspect-4*lift,4*lift+6*focus}*a;
        });
        return std::move(frame.pixels);
    }
};
} // namespace studio
