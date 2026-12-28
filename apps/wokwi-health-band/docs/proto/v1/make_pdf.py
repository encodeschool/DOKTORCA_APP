from reportlab.lib.pagesizes import A4, landscape
from reportlab.platypus import SimpleDocTemplate, Paragraph, Spacer, Table, TableStyle, Image as RLImage, PageBreak
from reportlab.lib import colors
from reportlab.lib.styles import getSampleStyleSheet, ParagraphStyle
from reportlab.lib.units import mm
from pathlib import Path
root=Path('/mnt/data/smart_health_wristband')
out=root/'docs'/'SALOMAT_wristband_assembly_guide.pdf'
styles=getSampleStyleSheet(); styles.add(ParagraphStyle(name='Small',parent=styles['BodyText'],fontSize=8.5,leading=11))
doc=SimpleDocTemplate(str(out),pagesize=A4,rightMargin=16*mm,leftMargin=16*mm,topMargin=14*mm,bottomMargin=14*mm)
story=[]
story += [Paragraph('SALOMAT — Sensor-only Smart Wristband',styles['Title']),Paragraph('Prototype CAD package • Assembly and dimensional guide',styles['Heading2']),Spacer(1,5*mm)]
img=root/'preview'/'exploded_assembly.png'
story.append(RLImage(str(img),width=175*mm,height=111*mm))
story += [Spacer(1,4*mm),Paragraph('<b>Nominal enclosure envelope:</b> 82 × 48 × 18 mm. <b>Strap:</b> 20 mm wide, adjustable perforated TPU concept. <b>Display:</b> none.',styles['BodyText']),Spacer(1,4*mm)]
story.append(Paragraph('Parts included',styles['Heading1']))
data=[['Part','Qty','Suggested material','Notes'],['Enclosure base','1','PETG','Main cavity, board standoffs, optical aperture, provisional side ports'],['Enclosure lid','1','PETG','Locating lip and M2 fastener holes'],['Sensor bezel','1','Black TPU/PETG','Retains clear optical window'],['Long strap','1','TPU 95A','Perforated adjustment section'],['Short strap / buckle','1','TPU 95A','Prototype buckle geometry'],['Strap keeper','1','TPU 95A','Keeps excess strap in place'],['Fit-check coupon','1','PETG','Checks aperture and pin sizing']]
t=Table(data,colWidths=[31*mm,12*mm,31*mm,100*mm],repeatRows=1)
t.setStyle(TableStyle([('BACKGROUND',(0,0),(-1,0),colors.HexColor('#263b45')),('TEXTCOLOR',(0,0),(-1,0),colors.white),('GRID',(0,0),(-1,-1),0.35,colors.HexColor('#b8c5ca')),('FONTSIZE',(0,0),(-1,-1),8),('VALIGN',(0,0),(-1,-1),'TOP'),('ROWBACKGROUNDS',(0,1),(-1,-1),[colors.white,colors.HexColor('#f1f5f6')]),('LEFTPADDING',(0,0),(-1,-1),5),('RIGHTPADDING',(0,0),(-1,-1),5),('TOPPADDING',(0,0),(-1,-1),5),('BOTTOMPADDING',(0,0),(-1,-1),5)]))
story.append(t)
story += [Spacer(1,5*mm),Paragraph('Assembly sequence',styles['Heading1'])]
steps=['Print a small fit-check coupon before printing all parts. Confirm the 13.5 mm sensor aperture and the 3.0–3.2 mm strap pin fit.','Install a clear polycarbonate/acrylic optical window in the underside aperture. Use a black opaque silicone/TPU gasket around it to block ambient light.','Mount the MAX30102 board immediately behind the window and align the optical components with the aperture.','Install the ESP32 DevKit and MPU6050 on insulated standoffs. Verify the exact board hole pattern and connector location; the CAD mounts are provisional.','Place a protected LiPo cell in a padded retainer. Keep wiring away from screw bosses and sharp edges. Use a compatible charging/protection circuit.','Attach the lid with M2 screws. Attach the strap halves using compatible hinge pins/spring bars. Check comfort and sensor contact without excessive pressure.']
for i,s in enumerate(steps,1): story.append(Paragraph(f'{i}. {s}',styles['Small']))
story += [Spacer(1,4*mm),Paragraph('Critical prototype limitations',styles['Heading1']),Paragraph('This is a first-pass mechanical concept, not a validated medical device or production-ready enclosure. ESP32 DevKit dimensions, mounting-hole positions, MAX30102 breakout size, battery size, USB connector position and button geometry vary by supplier. Measure the exact parts and revise the parametric CAD before final printing. Do not use this prototype for diagnosis, emergency response or clinical decisions. Use only a protected LiPo cell and a proper charger/protection circuit; do not charge an unprotected cell inside the enclosure.',styles['Small'])]
doc.build(story)
print(out)
