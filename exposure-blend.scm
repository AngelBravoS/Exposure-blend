#!/usr/bin/env gimp-script-fu-interpreter-3.0
;; exposure-blend.scm: Blend 3 bracketed exposures.
;; Copyright (C) 2006-2009 by J.D. Smith <jdtsmith _at gmail _dot com>
;;
;; Version 1.4 - Adapted for GIMP 3.2 Script-Fu
;; Version 1.3c (Feb, 2009) for Gimp v2.6 and later
;;
;;#############################################################################
;;
;; LICENSE
;;
;;  Copyright (C) 2006 J.D. Smith
;;
;;  exposure-blend is free software; you can redistribute it and/or
;;  modify it under the terms of the GNU General Public License as
;;  published by the Free Software Foundation; either version 2, or (at
;;  your option) any later version.
;;
;;  exposure-blend is distributed in the hope that it will be useful,
;;  but WITHOUT ANY WARRANTY; without even the implied warranty of
;;  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU
;;  General Public License for more details.
;;
;;  You should have received a copy of the GNU General Public License
;;  along with exposure-blend; see the file COPYING.  If not, write to
;;  the Free Software Foundation, Inc., 51 Franklin Street, Fifth
;;  Floor, Boston, MA 02110-1301, USA.
;;
;;#############################################################################

(define script-fu-exposure-blend-options
  (list SF-ADJUSTMENT _"Blend Mask Blur Radius" '(8 1 1024 1 15 0 1)
        SF-OPTION     _"Blur Type/Edge Protection"
                      '("Gaussian/None" "Selective/Low" "Selective/Medium" "Selective/High")
        SF-OPTION     _"Dark Mask Grayscale" '("Dark" "Normal" "Bright")
        SF-OPTION     _"Bright Mask Grayscale" '("Bright (inverted)"
                                                 "Normal (inverted)"
                                                 "Dark (inverted)")
        SF-TOGGLE     _"Dark Takes Precedence"      FALSE
        SF-TOGGLE     _"Auto-Trim Mask Histograms"  FALSE))

(define script-fu-exposure-blend-copyright
  (list "J.D. Smith <jdtsmith _at gmail _dot com>"
        "J.D. Smith"
        "2006-2009"))

(define (eb-pow2 exp)
  (let loop ((i exp) (acc 1))
    (if (<= i 0)
        acc
        (loop (- i 1) (* acc 2)))))

(define EXP-IM-TYPE-MASK 3)
(define EXP-IM-TYPE-OFF  17)

(define EXP-BLUR-THRESHOLD-MASK 3)
(define EXP-BLUR-THRESHOLD-OFF  19)

(define EXP-BLUR-RAD-MASK 1023)
(define EXP-BLUR-RAD-OFF 21)

(define EXP-OFFSET (eb-pow2 15))
(define EXP-NORMAL (+ EXP-OFFSET 0))
(define EXP-DARK   (+ EXP-OFFSET 1))
(define EXP-BRIGHT (+ EXP-OFFSET 2))

(define exposure-blend-message "")

(define (eb-get-layers-list img)
  (let ((res (car (gimp-image-get-layers img))))
    (if (vector? res)
        (vector->list res)
        res)))

(define (eb-get-channels-list img)
  (let ((res (car (gimp-image-get-channels img))))
    (if (vector? res)
        (vector->list res)
        res)))

(define (eb-get-active-layer img)
  (let* ((sel (car (gimp-image-get-selected-layers img)))
         (lst (if (vector? sel) (vector->list sel) sel)))
    (if (null? lst)
        -1
        (car lst))))

(define (eb-blur-channel img channel blur-rad blur-thresh)
  (if (= blur-thresh 0)
      (let ((filter (car (gimp-drawable-filter-new channel "gegl:gaussian-blur" ""))))
        (gimp-drawable-filter-configure filter LAYER-MODE-REPLACE 1.0
                                        "std-dev-x" (* blur-rad 0.5)
                                        "std-dev-y" (* blur-rad 0.5))
        (gimp-drawable-merge-filter channel filter))
      (let ((filter (car (gimp-drawable-filter-new channel "gegl:median-blur" ""))))
        (gimp-drawable-filter-configure filter LAYER-MODE-REPLACE 1.0
                                        "radius" (max 1 (inexact->exact (truncate (/ blur-rad 2)))))
        (gimp-drawable-merge-filter channel filter))))

(define (script-fu-exposure-blend-compose-tattoo img-type blur-rad blur-thresh)
  (+ (* (- img-type EXP-OFFSET) (eb-pow2 EXP-IM-TYPE-OFF))
     (* blur-thresh (eb-pow2 EXP-BLUR-THRESHOLD-OFF))
     (* blur-rad    (eb-pow2 EXP-BLUR-RAD-OFF))))

(define (bit-mask value offset mask)
  (modulo (quotient value (eb-pow2 offset)) (+ mask 1)))

(define (script-fu-exposure-blend-decompose-tattoo tattoo)
  (list
   (+ EXP-OFFSET (bit-mask tattoo EXP-IM-TYPE-OFF EXP-IM-TYPE-MASK))
   (bit-mask tattoo EXP-BLUR-RAD-OFF EXP-BLUR-RAD-MASK)
   (bit-mask tattoo EXP-BLUR-THRESHOLD-OFF EXP-BLUR-THRESHOLD-MASK)))

(define (script-fu-exposure-blend-name type)
  (cond
   ((= type EXP-NORMAL) _"Normal Exp")
   ((= type EXP-BRIGHT) _"Bright Exp")
   ((= type EXP-DARK)   _"Dark Exp")
   (else                _"Unknown")))

(define (script-fu-exposure-blend-copy from to offset)
  (let* ((pasted (begin
                   (gimp-edit-copy (vector from))
                   (car (gimp-edit-paste to FALSE))))
         (float (if (vector? pasted) (vector-ref pasted 0) pasted))
         (offs (gimp-drawable-get-offsets from)))
    (if (and (equal? offset 'offset)
             (or (not (= (car offs) 0)) (not (= (cadr offs) 0))))
        (gimp-layer-set-offsets float (car offs) (cadr offs)))
    (gimp-floating-sel-anchor float)))

(define (script-fu-exposure-blend-mask img layer type blur-rad blur-thresh regen)
  (let* ((target-tattoo (script-fu-exposure-blend-compose-tattoo
                         type blur-rad blur-thresh))
         (source-layer (car (gimp-image-get-layer-by-tattoo img type)))
         (channel
          (let loop ((lst (eb-get-channels-list img)))
            (if (null? lst) '()
                (if (= (car (gimp-item-get-tattoo (car lst)))
                       target-tattoo)
                    (car lst)
                    (loop (cdr lst))))))
         (mask (car (gimp-layer-get-mask layer))))

    (if (= mask -1)
        (begin
          (set! mask (car (gimp-layer-create-mask layer ADD-MASK-WHITE)))
          (gimp-layer-add-mask layer mask)))

    (if (or (null? channel) regen)
        (begin
          (if (not (null? channel))
              (gimp-image-remove-channel img channel))
          (let* ((width  (car (gimp-drawable-get-width layer)))
                 (height (car (gimp-drawable-get-height layer)))
                 (name (string-append
                        (script-fu-exposure-blend-name type)
                        " ("
                        (number->string blur-rad)
                        "pix "
                        (if (= blur-thresh 0)
                            "gauss"
                            (string-append "edges "
                                           (cond
                                            ((= blur-thresh 1) "low")
                                            ((= blur-thresh 2) "med")
                                            ((= blur-thresh 3) "high"))))
                        ")")))
            (set! channel
                  (car (gimp-channel-new img name width height 100 "black"))))

          (gimp-item-set-visible channel FALSE)
          (gimp-item-set-tattoo  channel target-tattoo)
          (gimp-image-insert-channel img channel 0 -1)
          (script-fu-exposure-blend-copy source-layer channel 'offset)

          (eb-blur-channel img channel blur-rad blur-thresh))
        (set! exposure-blend-message
              (string-append exposure-blend-message
                             "  " (car (gimp-item-get-name channel)) "\n")))
    (script-fu-exposure-blend-copy channel mask FALSE)
    mask))

(define (script-fu-exposure-blend-set-masks img draw blur-rad blur-thresh
                                            mask-dark mask-bright
                                            dark-precedence
                                            auto-trim regen)
  (let* ((layers (eb-get-layers-list img))
         (dark-mask-type
          (cond ((= mask-dark 0) EXP-DARK)
                ((= mask-dark 1) EXP-NORMAL)
                ((= mask-dark 2) EXP-BRIGHT)))
         (bright-mask-type
          (cond ((= mask-bright 0) EXP-BRIGHT)
                ((= mask-bright 1) EXP-NORMAL)
                ((= mask-bright 2) EXP-DARK)))
         (regen (= regen TRUE))
         (dark-precedence (= dark-precedence TRUE))
         (auto-trim (= auto-trim TRUE))
         (cnt 0)
         (mask '()) (tattoo '()) (dark #f) (bright #f))

    (gimp-context-push)
    (gimp-image-undo-group-start img)

    (set! exposure-blend-message "")
    (for-each
     (lambda (layer)
       (set! tattoo (car (gimp-item-get-tattoo layer)))
       (set! dark   (= tattoo EXP-DARK))
       (set! bright (= tattoo EXP-BRIGHT))

       (if (or dark bright)
           (begin
             (if (or (and dark dark-precedence)
                     (and bright (not dark-precedence)))
                 (begin
                   (if (not (= cnt 0))
                       (gimp-image-raise-item-to-top img layer))
                   (gimp-image-set-selected-layers img (vector layer))))

             (set! mask
                   (script-fu-exposure-blend-mask
                    img layer
                    (if bright bright-mask-type dark-mask-type)
                    blur-rad blur-thresh regen))

             (if auto-trim (gimp-drawable-levels-stretch mask))
             (if bright (gimp-drawable-invert mask FALSE))))
       (set! cnt (+ cnt 1)))
     layers)

    (gimp-image-undo-group-end img)
    (gimp-context-pop)
    (gimp-displays-flush)
    (if (> (string-length exposure-blend-message) 0)
        (gimp-message (string-append "Reused saved masks:\n"
                                     exposure-blend-message)))))

(apply script-fu-register
       (append
        (list
         "script-fu-exposure-blend-set-masks"
         _"Reset Blend Details..."
         _"Reset Blended Exposure Details")
        script-fu-exposure-blend-copyright
        (list
         0
         SF-IMAGE       "IMAGE"            0
         SF-DRAWABLE    "(unused) Drawable" 0)
        script-fu-exposure-blend-options
        (list
         SF-TOGGLE  "_Regenerate Masks"  FALSE)))

(script-fu-menu-register "script-fu-exposure-blend-set-masks"
                         "<Image>/Filters/Exposure Blend")

(define (script-fu-exposure-blend img_f img_dark_f img_bright_f blur-rad
                                  blur-thresh mask-dark mask-bright
                                  dark-precedence auto-trim scale-image)
  (let* ((img (car (gimp-file-load RUN-INTERACTIVE img_f)))
         (img-dark (car (gimp-file-load RUN-INTERACTIVE img_dark_f)))
         (img-bright (car (gimp-file-load RUN-INTERACTIVE img_bright_f)))

         (layer (car (eb-get-layers-list img)))
         (layer-dark (car (gimp-layer-new-from-drawable
                           (car (eb-get-layers-list img-dark))
                           img)))
         (layer-bright (car (gimp-layer-new-from-drawable
                             (car (eb-get-layers-list img-bright))
                             img)))
         (scale '()) (width '()) (height '()))

    (gimp-context-push)
    (gimp-image-undo-disable img)

    (gimp-image-delete img-dark)
    (gimp-image-delete img-bright)

    (gimp-item-set-name
     layer
     (string-append "Normal Exp: "
                    (car (reverse (strbreakup img_f "/")))))
    (gimp-item-set-tattoo layer EXP-NORMAL)

    (gimp-image-insert-layer img layer-bright 0 -1)
    (gimp-item-set-name
     layer-bright
     (string-append "Bright Exp: "
                    (car (reverse (strbreakup img_bright_f "/")))))
    (gimp-item-set-tattoo layer-bright EXP-BRIGHT)
    (gimp-layer-add-alpha layer-bright)
    (gimp-layer-set-opacity layer-bright 50)

    (gimp-image-insert-layer img layer-dark 0 (if (= dark-precedence TRUE) -1 1))
    (gimp-item-set-name
     layer-dark
     (string-append "Dark Exp: "
                    (car (reverse (strbreakup img_dark_f "/")))))
    (gimp-item-set-tattoo layer-dark EXP-DARK)
    (gimp-layer-add-alpha layer-dark)

    (if (not (equal? scale-image ""))
        (begin
          (set! width (car (gimp-drawable-get-width layer)))
          (set! height (car (gimp-drawable-get-height layer)))
          (set! scale (/ (string->number scale-image) (max width height)))

          (gimp-layer-scale layer (* width scale) (* height scale) FALSE)
          (gimp-layer-scale layer-dark
                            (* (car (gimp-drawable-get-width  layer-dark)) scale)
                            (* (car (gimp-drawable-get-height layer-dark)) scale)
                            FALSE)
          (gimp-layer-scale layer-bright
                            (* (car (gimp-drawable-get-width  layer-bright)) scale)
                            (* (car (gimp-drawable-get-height layer-bright)) scale)
                            FALSE)
          (gimp-image-resize-to-layers img)))

    (script-fu-exposure-blend-set-masks img '() blur-rad blur-thresh
                                        mask-dark mask-bright
                                        dark-precedence auto-trim FALSE)

    (gimp-image-undo-enable img)
    (gimp-display-new img)
    (gimp-context-pop)))

(apply script-fu-register
       (append
        (list
         "script-fu-exposure-blend"
         _"Blend..."
         _"Blend Bracketed Exposures")
        script-fu-exposure-blend-copyright
        (list
         0
         SF-FILENAME   _"Normal Exposure"            "normal.jpg"
         SF-FILENAME   _"Short Exposure (Dark)"      "dark.jpg"
         SF-FILENAME   _"Long Exposure (Bright)"     "bright.jpg")
        script-fu-exposure-blend-options
        (list SF-STRING _"Scale Largest Image Dimension to" "")))

(script-fu-menu-register "script-fu-exposure-blend"
                         "<Image>/Filters/Exposure Blend")

(define (script-fu-exposure-blend-align img align-set)
  (let* ((layers (eb-get-layers-list img))
         (tattoo '()) (dark #f) (bright #f) (do-align #f))
    (gimp-image-undo-group-start img)
    (for-each
     (lambda (layer)
       (set! tattoo (car (gimp-item-get-tattoo layer)))
       (set! dark (= tattoo EXP-DARK))
       (set! bright (= tattoo EXP-BRIGHT))
       (set! do-align (or (and dark   (equal? align-set 'dark))
                          (and bright (equal? align-set 'bright))))
       (gimp-item-set-visible
        layer (if (or (equal? align-set 'off)
                      (= tattoo EXP-NORMAL)
                      do-align)
                  TRUE FALSE))

       (if (or dark bright)
           (begin
             (gimp-layer-set-mode layer (if do-align
                                            LAYER-MODE-DIFFERENCE LAYER-MODE-NORMAL))
             (gimp-layer-set-apply-mask layer (if do-align FALSE TRUE))
             (if do-align
                 (begin
                   (gimp-layer-set-opacity layer 100)
                   (gimp-layer-set-edit-mask layer FALSE)
                   (gimp-image-set-selected-layers img (vector layer)))))))
     layers)
    (gimp-image-undo-group-end img)
    (gimp-displays-flush)
    (if (not (equal? align-set 'off))
        (gimp-message
         "Select Move Tool. Use arrow keys for 1 pixel movements."))))

(define (script-fu-exposure-blend-align-off img draw)
  (script-fu-exposure-blend-align img 'off))
(define (script-fu-exposure-blend-align-bright img draw)
  (script-fu-exposure-blend-align img 'bright))
(define (script-fu-exposure-blend-align-dark img draw)
  (script-fu-exposure-blend-align img 'dark))

(for-each
 (lambda (x)
   (apply script-fu-register
          (append
           (list
            (string-append "script-fu-exposure-blend-align-" x)
            (string-append (make-string 1 (char-upcase (string-ref x 0)))
                           (substring x 1))
            (string-append _"Differencing Mode for Aligning Exposures: " x))
           script-fu-exposure-blend-copyright
           (list
            0
            SF-IMAGE      "IMAGE"             0
            SF-DRAWABLE    "(unused) Drawable" 0)))
   (script-fu-menu-register
    (string-append "script-fu-exposure-blend-align-" x)
    "<Image>/Filters/Exposure Blend/Align Exposures"))
 '("dark" "bright" "off"))

(define (script-fu-exposure-blend-crop-image img draw)
  (let* ((layers (eb-get-layers-list img))
         (x '()) (y '()) (offs '()) (xt '()) (yt '()) (x2 '()) (y2 '()))
    (for-each
     (lambda (layer)
       (set! offs (gimp-drawable-get-offsets layer))
       (set! x (if (not (null? x)) (max x (car offs)) (car offs)))
       (set! y (if (not (null? y)) (max y (cadr offs)) (cadr offs)))
       (set! xt (- (+ (car (gimp-drawable-get-width layer)) (car offs)) 1))
       (set! yt (- (+ (car (gimp-drawable-get-height layer)) (cadr offs)) 1))
       (set! y2 (if (not (null? y2)) (min y2 yt) yt))
       (set! x2 (if (not (null? x2)) (min x2 xt) xt)))
     layers)
    (gimp-message (string-append _"Trimmed image to: "
                                 (number->string (+ (- x2 x) 1))
                                 "x"
                                 (number->string (+ (- y2 y) 1))
                                 " ["
                                 (number->string x)
                                 ", "
                                 (number->string y) "]"))
    (gimp-image-crop img (+ (- x2 x) 1) (+ (- y2 y) 1) x y)))

(apply script-fu-register
       (append
        (list
         "script-fu-exposure-blend-crop-image"
         _"Trim Image to Overlap Area"
         _"Trim image to combined layer overlap")
        script-fu-exposure-blend-copyright
        (list
         0
         SF-IMAGE      "IMAGE"             0
         SF-DRAWABLE    "(unused) Drawable" 0)))

(script-fu-menu-register
 "script-fu-exposure-blend-crop-image"
 "<Image>/Filters/Exposure Blend/Align Exposures")

(define (script-fu-exposure-blend-save-mask img draw)
  (let* ((layer (eb-get-active-layer img))
         (mask (if (not (= layer -1)) (car (gimp-layer-get-mask layer)) -1)))
    (if (or (= layer -1) (= mask -1))
        (gimp-message _"Active layer has no mask to save.")
        (let* ((width  (car (gimp-drawable-get-width layer)))
               (height (car (gimp-drawable-get-height layer)))
               (name (string-append "EB: " (car (gimp-item-get-name layer))))
               (channel (car (gimp-channel-new img name width height 100 "black"))))
          (gimp-item-set-visible channel FALSE)
          (gimp-image-insert-channel img channel 0 -1)
          (script-fu-exposure-blend-copy mask channel FALSE)))))

(apply script-fu-register
       (append
        (list
         "script-fu-exposure-blend-save-mask"
         _"Save Layer's Mask as Channel"
         _"Save the mask of the current layer as a new channel")
        script-fu-exposure-blend-copyright
        (list
         0
         SF-IMAGE      "IMAGE"             0
         SF-DRAWABLE    "(unused) Drawable" 0)))

(script-fu-menu-register
 "script-fu-exposure-blend-save-mask"
 "<Image>/Filters/Exposure Blend/Masks")

(define (script-fu-exposure-blend-apply-mask img draw)
  (let* ((layer (eb-get-active-layer img))
         (mask (if (not (= layer -1)) (car (gimp-layer-get-mask layer)) -1))
         (channel
          (let loop ((lst (eb-get-channels-list img)))
            (if (null? lst) '()
                (if (= (car (gimp-item-get-visible (car lst))) TRUE)
                    (car lst)
                    (loop (cdr lst)))))))
    (gimp-image-undo-group-start img)
    (if (= layer -1)
        (gimp-message _"No layer selected, aborting.")
        (if (not (null? channel))
            (begin
              (if (= mask -1)
                  (begin
                    (set! mask
                          (car (gimp-layer-create-mask layer ADD-MASK-WHITE)))
                    (gimp-layer-add-mask layer mask)))
              (script-fu-exposure-blend-copy channel mask FALSE)
              (gimp-item-set-visible channel FALSE)
              (gimp-displays-flush))
            (gimp-message _"No visible channel found, aborting.")))
    (gimp-image-undo-group-end img)))

(apply script-fu-register
       (append
        (list
         "script-fu-exposure-blend-apply-mask"
         _"Apply First Visible Channel as Layer Mask"
         _"Use the first visible channel as the mask for the selected layer")
        script-fu-exposure-blend-copyright
        (list
         0
         SF-IMAGE      "IMAGE"              0
         SF-DRAWABLE    "(unused) Drawable" 0)))

(script-fu-menu-register
 "script-fu-exposure-blend-apply-mask"
 "<Image>/Filters/Exposure Blend/Masks")
